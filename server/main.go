package main

import (
	"context"
	"embed"
	"flag"
	"io/fs"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"
)

//go:embed web/*
var webAssets embed.FS

func envOrDefault(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}

func main() {
	addr := flag.String("addr", envOrDefault("AGROLOG_ADDR", ":8080"), "HTTP listen address")
	dataDir := flag.String("data", envOrDefault("AGROLOG_DATA", "./agro_log_data"), "Data directory (WebDAV root)")
	user := flag.String("user", envOrDefault("AGROLOG_USER", ""), "Optional Basic Auth username")
	pass := flag.String("pass", envOrDefault("AGROLOG_PASS", ""), "Optional Basic Auth password")
	flag.Parse()

	store, err := NewStore(*dataDir)
	if err != nil {
		log.Fatalf("[Main] 初始化存储失败: %v", err)
	}

	mux := http.NewServeMux()

	// REST API for WebUI & automation
	api := NewAPI(store, *user, *pass)
	api.Register(mux)

	// Joplin-style WebDAV mounted at both /AgroLog/ and /webdav/
	davAgro := NewWebDavHandler(*dataDir, "/AgroLog", *user, *pass)
	davAlt := NewWebDavHandler(*dataDir, "/webdav", *user, *pass)
	mux.Handle("/AgroLog/", davAgro)
	mux.Handle("/AgroLog", davAgro)
	mux.Handle("/webdav/", davAlt)
	mux.Handle("/webdav", davAlt)

	// Embedded WebUI
	sub, err := fs.Sub(webAssets, "web")
	if err != nil {
		log.Fatalf("[Main] 加载内嵌 WebUI 资源失败: %v", err)
	}
	fileServer := http.FileServer(http.FS(sub))
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		if *user != "" || *pass != "" {
			u, p, ok := r.BasicAuth()
			if !ok || u != *user || p != *pass {
				w.Header().Set("WWW-Authenticate", `Basic realm="AgroLog WebUI"`)
				http.Error(w, "Unauthorized", http.StatusUnauthorized)
				return
			}
		}
		fileServer.ServeHTTP(w, r)
	})

	srv := &http.Server{
		Addr:              *addr,
		Handler:           mux,
		ReadHeaderTimeout: 10 * time.Second,
	}

	go func() {
		log.Printf("[Main] AgroLog Go 服务端已启动: http://%s (WebUI=/, WebDAV=/AgroLog/ 或 /webdav/, Data=%s, Auth=%v)", *addr, *dataDir, *user != "" || *pass != "")
		if err := srv.ListenAndServe(); err != nil && err != http.ErrServerClosed {
			log.Fatalf("[Main] 服务监听异常: %v", err)
		}
	}()

	sigCh := make(chan os.Signal, 1)
	signal.Notify(sigCh, syscall.SIGINT, syscall.SIGTERM)
	<-sigCh
	log.Printf("[Main] 正在优雅关闭服务...")
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	_ = srv.Shutdown(ctx)
	log.Printf("[Main] 服务已停止")
}
