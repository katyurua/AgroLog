package main

import (
	"crypto/md5"
	"encoding/hex"
	"encoding/xml"
	"fmt"
	"io"
	"log"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strings"
)

type WebDavHandler struct {
	rootDir  string
	prefix   string
	username string
	password string
}

func NewWebDavHandler(rootDir, prefix, username, password string) *WebDavHandler {
	return &WebDavHandler{
		rootDir:  filepath.Clean(rootDir),
		prefix:   strings.TrimSuffix(prefix, "/"),
		username: username,
		password: password,
	}
}

func (h *WebDavHandler) checkAuth(w http.ResponseWriter, r *http.Request) bool {
	if h.username == "" && h.password == "" {
		return true
	}
	u, p, ok := r.BasicAuth()
	if !ok || u != h.username || p != h.password {
		w.Header().Set("WWW-Authenticate", `Basic realm="AgroLog WebDAV"`)
		http.Error(w, "Unauthorized", http.StatusUnauthorized)
		return false
	}
	return true
}

func (h *WebDavHandler) resolveSafePath(urlPath string) (string, bool) {
	rel := strings.TrimPrefix(urlPath, h.prefix)
	decoded, err := url.PathUnescape(rel)
	if err != nil {
		return "", false
	}
	cleaned := filepath.Clean("/" + decoded)
	target := filepath.Join(h.rootDir, filepath.FromSlash(cleaned))
	if target != h.rootDir && !strings.HasPrefix(target, h.rootDir+string(os.PathSeparator)) {
		return "", false
	}
	return target, true
}

func computeETag(info os.FileInfo) string {
	raw := fmt.Sprintf("%d-%d", info.Size(), info.ModTime().UnixMilli())
	sum := md5.Sum([]byte(raw))
	return `"` + hex.EncodeToString(sum[:]) + `"`
}

func (h *WebDavHandler) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	if !h.checkAuth(w, r) {
		return
	}
	target, ok := h.resolveSafePath(r.URL.Path)
	if !ok {
		http.Error(w, "Invalid path", http.StatusForbidden)
		return
	}

	switch strings.ToUpper(r.Method) {
	case "OPTIONS":
		w.Header().Set("DAV", "1, 2")
		w.Header().Set("Allow", "OPTIONS, GET, HEAD, PUT, DELETE, PROPFIND, MKCOL, MOVE")
		w.Header().Set("MS-Author-Via", "DAV")
		w.WriteHeader(http.StatusOK)

	case "PROPFIND":
		h.handlePropfind(w, r, target)

	case "MKCOL":
		if _, err := os.Stat(target); err == nil {
			http.Error(w, "Already exists", http.StatusMethodNotAllowed)
			return
		}
		if _, err := os.Stat(filepath.Dir(target)); err != nil {
			http.Error(w, "Parent does not exist", http.StatusConflict)
			return
		}
		if err := os.Mkdir(target, 0o755); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		w.WriteHeader(http.StatusCreated)

	case "GET", "HEAD":
		info, err := os.Stat(target)
		if err != nil {
			http.NotFound(w, r)
			return
		}
		if info.IsDir() {
			w.WriteHeader(http.StatusOK)
			if r.Method == "GET" {
				_, _ = w.Write([]byte("AgroLog WebDAV Directory"))
			}
			return
		}
		ct := "application/octet-stream"
		if strings.HasSuffix(target, ".json") {
			ct = "application/json; charset=utf-8"
		} else if strings.HasSuffix(target, ".webp") {
			ct = "image/webp"
		}
		w.Header().Set("Content-Type", ct)
		w.Header().Set("Content-Length", fmt.Sprintf("%d", info.Size()))
		w.Header().Set("ETag", computeETag(info))
		w.Header().Set("Last-Modified", info.ModTime().UTC().Format(http.TimeFormat))
		if r.Method == "HEAD" {
			w.WriteHeader(http.StatusOK)
			return
		}
		f, err := os.Open(target)
		if err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		defer f.Close()
		_, _ = io.Copy(w, f)

	case "PUT":
		if err := os.MkdirAll(filepath.Dir(target), 0o755); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		_, statErr := os.Stat(target)
		existed := statErr == nil
		tmp := target + ".tmp"
		out, err := os.Create(tmp)
		if err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		if _, err := io.Copy(out, r.Body); err != nil {
			_ = out.Close()
			_ = os.Remove(tmp)
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		_ = out.Close()
		if err := os.Rename(tmp, target); err != nil {
			_ = os.Remove(tmp)
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		info, _ := os.Stat(target)
		if info != nil {
			w.Header().Set("ETag", computeETag(info))
		}
		log.Printf("[WebDAV] PUT %s (existed=%v)", r.URL.Path, existed)
		if existed {
			w.WriteHeader(http.StatusNoContent)
		} else {
			w.WriteHeader(http.StatusCreated)
		}

	case "DELETE":
		info, err := os.Stat(target)
		if err != nil {
			http.NotFound(w, r)
			return
		}
		if info.IsDir() {
			err = os.RemoveAll(target)
		} else {
			err = os.Remove(target)
		}
		if err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		log.Printf("[WebDAV] DELETE %s", r.URL.Path)
		w.WriteHeader(http.StatusNoContent)

	case "MOVE":
		destHeader := r.Header.Get("Destination")
		if destHeader == "" {
			http.Error(w, "Missing Destination", http.StatusBadRequest)
			return
		}
		destURL, err := url.Parse(destHeader)
		if err != nil {
			http.Error(w, "Invalid Destination", http.StatusBadRequest)
			return
		}
		destPath, ok := h.resolveSafePath(destURL.Path)
		if !ok {
			http.Error(w, "Invalid destination path", http.StatusForbidden)
			return
		}
		if _, err := os.Stat(filepath.Dir(destPath)); err != nil {
			http.Error(w, "Destination parent does not exist", http.StatusConflict)
			return
		}
		if err := os.Rename(target, destPath); err != nil {
			http.Error(w, err.Error(), http.StatusInternalServerError)
			return
		}
		w.WriteHeader(http.StatusCreated)

	default:
		http.Error(w, "Method not allowed", http.StatusMethodNotAllowed)
	}
}

type davMultistatus struct {
	XMLName   xml.Name      `xml:"D:multistatus"`
	XmlnsD    string        `xml:"xmlns:D,attr"`
	Responses []davResponse `xml:"D:response"`
}

type davResponse struct {
	Href     string      `xml:"D:href"`
	Propstat davPropstat `xml:"D:propstat"`
}

type davPropstat struct {
	Prop   davProp `xml:"D:prop"`
	Status string  `xml:"D:status"`
}

type davProp struct {
	LastModified  string          `xml:"D:getlastmodified"`
	ETag          string          `xml:"D:getetag"`
	ResourceType  davResourceType `xml:"D:resourcetype"`
	ContentLength string          `xml:"D:getcontentlength,omitempty"`
}

type davResourceType struct {
	Collection *struct{} `xml:"D:collection,omitempty"`
}

func (h *WebDavHandler) handlePropfind(w http.ResponseWriter, r *http.Request, target string) {
	info, err := os.Stat(target)
	if err != nil {
		http.NotFound(w, r)
		return
	}
	depth := r.Header.Get("Depth")
	if depth == "" {
		depth = "1"
	}

	type fsItem struct {
		path string
		info os.FileInfo
	}
	items := []fsItem{{path: target, info: info}}
	if info.IsDir() && depth != "0" {
		entries, err := os.ReadDir(target)
		if err == nil {
			for _, e := range entries {
				childPath := filepath.Join(target, e.Name())
				if ci, err := e.Info(); err == nil {
					items = append(items, fsItem{path: childPath, info: ci})
				}
			}
		}
	}

	ms := davMultistatus{
		XmlnsD:    "DAV:",
		Responses: make([]davResponse, 0, len(items)),
	}
	for _, it := range items {
		rel, err := filepath.Rel(h.rootDir, it.path)
		if err != nil {
			continue
		}
		href := h.prefix + "/"
		if rel != "." {
			parts := strings.Split(filepath.ToSlash(rel), "/")
			for i := range parts {
				parts[i] = url.PathEscape(parts[i])
			}
			href = h.prefix + "/" + strings.Join(parts, "/")
		}
		if it.info.IsDir() && !strings.HasSuffix(href, "/") {
			href += "/"
		}
		prop := davProp{
			LastModified: it.info.ModTime().UTC().Format(http.TimeFormat),
			ETag:         computeETag(it.info),
		}
		if it.info.IsDir() {
			prop.ResourceType.Collection = &struct{}{}
		} else {
			prop.ContentLength = fmt.Sprintf("%d", it.info.Size())
		}
		ms.Responses = append(ms.Responses, davResponse{
			Href: href,
			Propstat: davPropstat{
				Prop:   prop,
				Status: "HTTP/1.1 200 OK",
			},
		})
	}

	w.Header().Set("Content-Type", "application/xml; charset=utf-8")
	w.WriteHeader(207)
	_, _ = w.Write([]byte(xml.Header))
	_ = xml.NewEncoder(w).Encode(ms)
}
