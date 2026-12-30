package main

import (
	"crypto/rand"
	"encoding/csv"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"log"
	"os"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"sync"
	"time"
)

// Store persists AgroLog records directly in the Joplin-style WebDAV directory:
//   <root>/items/<id>.json
//   <root>/resources/<filename>
//   <root>/locks/*.lock
// This guarantees instant bidirectional sync with Android & Windows Flutter clients.
type Store struct {
	rootDir string
	mu      sync.RWMutex
}

func NewStore(rootDir string) (*Store, error) {
	abs, err := filepath.Abs(rootDir)
	if err != nil {
		return nil, err
	}
	for _, sub := range []string{"", "items", "resources", "locks"} {
		dir := filepath.Join(abs, sub)
		if err := os.MkdirAll(dir, 0o755); err != nil {
			return nil, err
		}
	}
	log.Printf("[Store] 初始化数据目录: %s", abs)
	return &Store{rootDir: abs}, nil
}

func (s *Store) ItemsDir() string     { return filepath.Join(s.rootDir, "items") }
func (s *Store) ResourcesDir() string { return filepath.Join(s.rootDir, "resources") }
func (s *Store) LocksDir() string     { return filepath.Join(s.rootDir, "locks") }

func newUUID() string {
	b := make([]byte, 16)
	_, _ = rand.Read(b)
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	h := hex.EncodeToString(b)
	return fmt.Sprintf("%s-%s-%s-%s-%s", h[0:8], h[8:12], h[12:16], h[16:20], h[20:32])
}

func nowMs() int64 {
	return time.Now().UTC().UnixMilli()
}

func strField(m map[string]any, key string) string {
	if m == nil {
		return ""
	}
	v, ok := m[key]
	if !ok || v == nil {
		return ""
	}
	if s, ok := v.(string); ok {
		return s
	}
	return fmt.Sprintf("%v", v)
}

func floatField(m map[string]any, key string) float64 {
	if m == nil {
		return 0
	}
	switch v := m[key].(type) {
	case float64:
		return v
	case float32:
		return float64(v)
	case int:
		return float64(v)
	case int64:
		return float64(v)
	case string:
		f, _ := strconv.ParseFloat(v, 64)
		return f
	default:
		return 0
	}
}

func optFloatField(m map[string]any, key string) *float64 {
	if m == nil || m[key] == nil {
		return nil
	}
	f := floatField(m, key)
	return &f
}

func int64Field(m map[string]any, key string) int64 {
	if m == nil {
		return 0
	}
	switch v := m[key].(type) {
	case float64:
		return int64(v)
	case int:
		return int64(v)
	case int64:
		return v
	case string:
		n, _ := strconv.ParseInt(v, 10, 64)
		return n
	default:
		return 0
	}
}

func (s *Store) ListAllRaw() ([]map[string]any, error) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return s.listAllRawLocked()
}

func (s *Store) listAllRawLocked() ([]map[string]any, error) {
	entries, err := os.ReadDir(s.ItemsDir())
	if err != nil {
		return nil, err
	}
	items := make([]map[string]any, 0, len(entries))
	for _, entry := range entries {
		if entry.IsDir() || !strings.HasSuffix(entry.Name(), ".json") {
			continue
		}
		data, err := os.ReadFile(filepath.Join(s.ItemsDir(), entry.Name()))
		if err != nil {
			log.Printf("[Store] 读取文件失败 %s: %v", entry.Name(), err)
			continue
		}
		var m map[string]any
		if err := json.Unmarshal(data, &m); err != nil {
			log.Printf("[Store] 解析损坏 JSON 跳过 %s: %v", entry.Name(), err)
			continue
		}
		if strField(m, "id") == "" {
			m["id"] = strings.TrimSuffix(entry.Name(), ".json")
		}
		items = append(items, m)
	}
	return items, nil
}

func (s *Store) ListByType(entityType string, includeDeleted bool) ([]map[string]any, error) {
	all, err := s.ListAllRaw()
	if err != nil {
		return nil, err
	}
	res := make([]map[string]any, 0)
	for _, item := range all {
		if strField(item, "type_") != entityType {
			continue
		}
		if !includeDeleted && item["deleted_at"] != nil {
			continue
		}
		res = append(res, item)
	}
	sort.Slice(res, func(i, j int) bool {
		if entityType == "care_plan" {
			si, sj := int64Field(res[i], "sort_order"), int64Field(res[j], "sort_order")
			if si != sj {
				return si < sj
			}
		}
		if entityType == "application_log" {
			return int64Field(res[i], "applied_at") > int64Field(res[j], "applied_at")
		}
		if entityType == "photo_log" {
			return int64Field(res[i], "logged_at") > int64Field(res[j], "logged_at")
		}
		if entityType == "harvest_log" {
			return int64Field(res[i], "harvested_at") > int64Field(res[j], "harvested_at")
		}
		return int64Field(res[i], "updated_at") > int64Field(res[j], "updated_at")
	})
	return res, nil
}

func (s *Store) GetByID(id string) (map[string]any, error) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	return s.getByIDLocked(id)
}

func (s *Store) getByIDLocked(id string) (map[string]any, error) {
	safe := filepath.Base(id)
	if safe == "" || safe == "." || safe == ".." {
		return nil, os.ErrNotExist
	}
	data, err := os.ReadFile(filepath.Join(s.ItemsDir(), safe+".json"))
	if err != nil {
		return nil, err
	}
	var m map[string]any
	if err := json.Unmarshal(data, &m); err != nil {
		return nil, err
	}
	return m, nil
}

func (s *Store) Save(entityType string, item map[string]any) (map[string]any, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.saveLocked(entityType, item)
}

func (s *Store) saveLocked(entityType string, item map[string]any) (map[string]any, error) {
	now := nowMs()
	id := strField(item, "id")
	if id == "" {
		id = newUUID()
	}
	item["id"] = id
	if entityType != "" {
		item["type_"] = entityType
	}
	if int64Field(item, "created_at") == 0 {
		item["created_at"] = now
	}
	item["updated_at"] = now
	if _, ok := item["deleted_at"]; !ok {
		item["deleted_at"] = nil
	}

	safe := filepath.Base(id)
	path := filepath.Join(s.ItemsDir(), safe+".json")
	encoded, err := json.MarshalIndent(item, "", "  ")
	if err != nil {
		return nil, err
	}
	tmp := path + ".tmp"
	if err := os.WriteFile(tmp, encoded, 0o644); err != nil {
		return nil, err
	}
	if err := os.Rename(tmp, path); err != nil {
		_ = os.Remove(tmp)
		return nil, err
	}
	return item, nil
}

func (s *Store) SoftDelete(id string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	item, err := s.getByIDLocked(id)
	if err != nil {
		return err
	}
	now := nowMs()
	item["deleted_at"] = now
	item["updated_at"] = now
	_, err = s.saveLocked(strField(item, "type_"), item)
	if err == nil {
		log.Printf("[Store] 软删除记录: type=%s id=%s", strField(item, "type_"), id)
	}
	return err
}

func (s *Store) Restore(id string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	item, err := s.getByIDLocked(id)
	if err != nil {
		return err
	}
	item["deleted_at"] = nil
	item["updated_at"] = nowMs()
	_, err = s.saveLocked(strField(item, "type_"), item)
	if err == nil {
		log.Printf("[Store] 恢复记录: type=%s id=%s", strField(item, "type_"), id)
	}
	return err
}

func (s *Store) Purge(id string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	safe := filepath.Base(id)
	item, _ := s.getByIDLocked(safe)
	err := os.Remove(filepath.Join(s.ItemsDir(), safe+".json"))
	if err == nil && item != nil && strField(item, "type_") == "photo_log" {
		fn := filepath.Base(strField(item, "image_filename"))
		if fn != "" && fn != "." && fn != ".." {
			_ = os.Remove(filepath.Join(s.ResourcesDir(), fn))
		}
	}
	if err == nil {
		log.Printf("[Store] 永久删除记录: id=%s", safe)
	}
	return err
}

func (s *Store) ExportCSV() (string, error) {
	all, err := s.ListAllRaw()
	if err != nil {
		return "", err
	}
	plants := make(map[string]string)
	var logs []map[string]any
	for _, it := range all {
		if it["deleted_at"] != nil {
			continue
		}
		if strField(it, "type_") == "plant" {
			plants[strField(it, "id")] = strField(it, "name")
		} else if strField(it, "type_") == "application_log" {
			logs = append(logs, it)
		}
	}
	sort.Slice(logs, func(i, j int) bool {
		return int64Field(logs[i], "applied_at") > int64Field(logs[j], "applied_at")
	})

	var sb strings.Builder
	sb.WriteString("\uFEFF") // UTF-8 BOM for Excel
	w := csv.NewWriter(&sb)
	_ = w.Write([]string{"施用时间", "植物名称", "投入品类型", "产品名称", "用量", "单位", "兑水量(L)", "折算质量(g)", "来源", "备注"})
	for _, l := range logs {
		dt := time.UnixMilli(int64Field(l, "applied_at")).Format(time.RFC3339)
		pid := strField(l, "plant_id")
		pName := plants[pid]
		if pName == "" {
			pName = pid
		}
		water := ""
		if l["water_volume_liters"] != nil {
			water = fmt.Sprintf("%.2f", floatField(l, "water_volume_liters"))
		}
		_ = w.Write([]string{
			dt,
			pName,
			strField(l, "input_type"),
			strField(l, "input_name_snapshot"),
			fmt.Sprintf("%.3f", floatField(l, "amount")),
			strField(l, "unit"),
			water,
			fmt.Sprintf("%.3f", floatField(l, "resolved_mass_grams")),
			strField(l, "source"),
			strField(l, "notes"),
		})
	}
	w.Flush()
	return sb.String(), w.Error()
}
