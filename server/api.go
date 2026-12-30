package main

import (
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"io"
	"log"
	"net/http"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"
)

type API struct {
	store    *Store
	username string
	password string
}

func NewAPI(store *Store, username, password string) *API {
	return &API{store: store, username: username, password: password}
}

func (a *API) writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func (a *API) writeErr(w http.ResponseWriter, status int, msg string) {
	a.writeJSON(w, status, map[string]any{"error": msg})
}

func (a *API) readJSON(r *http.Request) (map[string]any, error) {
	var m map[string]any
	err := json.NewDecoder(r.Body).Decode(&m)
	return m, err
}

func (a *API) withAuth(next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		if a.username == "" && a.password == "" {
			next(w, r)
			return
		}
		u, p, ok := r.BasicAuth()
		if !ok || u != a.username || p != a.password {
			w.Header().Set("WWW-Authenticate", `Basic realm="AgroLog WebUI"`)
			a.writeErr(w, http.StatusUnauthorized, "需要登录认证")
			return
		}
		next(w, r)
	}
}

func (a *API) Register(mux *http.ServeMux) {
	mux.HandleFunc("/api/health", func(w http.ResponseWriter, r *http.Request) {
		a.writeJSON(w, 200, map[string]any{"status": "ok", "time": nowMs()})
	})
	mux.HandleFunc("/api/dashboard", a.withAuth(a.handleDashboard))
	mux.HandleFunc("/api/analytics", a.withAuth(a.handleAnalytics))
	mux.HandleFunc("/api/calculator", a.withAuth(a.handleCalculator))

	entityRoutes := map[string]string{
		"/api/plants":            "plant",
		"/api/macro_fertilizers": "macro_fertilizer",
		"/api/micro_fertilizers": "micro_fertilizer",
		"/api/growth_regulators": "growth_regulator",
		"/api/pesticides":        "pesticide",
		"/api/care_plans":        "care_plan",
		"/api/application_logs":  "application_log",
		"/api/photo_logs":        "photo_log",
		"/api/harvest_logs":      "harvest_log",
	}
	for route, typ := range entityRoutes {
		entityType := typ
		mux.HandleFunc(route, a.withAuth(func(w http.ResponseWriter, r *http.Request) {
			a.handleCollection(w, r, entityType)
		}))
		mux.HandleFunc(route+"/", a.withAuth(func(w http.ResponseWriter, r *http.Request) {
			id := strings.TrimPrefix(r.URL.Path, route+"/")
			a.handleItem(w, r, entityType, id)
		}))
	}

	mux.HandleFunc("/api/care_plans/checkin", a.withAuth(a.handleCheckIn))
	mux.HandleFunc("/api/tank_mix", a.withAuth(a.handleTankMix))
	mux.HandleFunc("/api/photos/upload", a.withAuth(a.handlePhotoUpload))
	mux.HandleFunc("/api/resources/", a.withAuth(a.handleServeResource))
	mux.HandleFunc("/api/recycle_bin", a.withAuth(a.handleRecycleBin))
	mux.HandleFunc("/api/recycle_bin/restore", a.withAuth(a.handleRestore))
	mux.HandleFunc("/api/recycle_bin/purge", a.withAuth(a.handlePurge))
	mux.HandleFunc("/api/export/json", a.withAuth(a.handleExportJSON))
	mux.HandleFunc("/api/export/csv", a.withAuth(a.handleExportCSV))
	mux.HandleFunc("/api/import/json", a.withAuth(a.handleImportJSON))
}

func (a *API) handleDashboard(w http.ResponseWriter, r *http.Request) {
	all, err := a.store.ListAllRaw()
	if err != nil {
		a.writeErr(w, 500, err.Error())
		return
	}
	now := nowMs()
	counts := map[string]int{
		"plants": 0, "care_plans": 0, "application_logs": 0,
		"photo_logs": 0, "harvest_logs": 0, "inputs": 0, "deleted": 0,
	}
	plantNames := make(map[string]string)
	maxPhi := make(map[string]int64)
	var duePlans []map[string]any

	for _, it := range all {
		typ := strField(it, "type_")
		if it["deleted_at"] != nil {
			counts["deleted"]++
			continue
		}
		switch typ {
		case "plant":
			counts["plants"]++
			plantNames[strField(it, "id")] = strField(it, "name")
		case "macro_fertilizer", "micro_fertilizer", "growth_regulator", "pesticide":
			counts["inputs"]++
		case "photo_log":
			counts["photo_logs"]++
		case "harvest_log":
			counts["harvest_logs"]++
		case "application_log":
			counts["application_logs"]++
			safe := int64Field(it, "safe_harvest_date")
			pid := strField(it, "plant_id")
			if safe > now && safe > maxPhi[pid] {
				maxPhi[pid] = safe
			}
		case "care_plan":
			counts["care_plans"]++
			if int64Field(it, "enabled") == 1 {
				mode := strField(it, "plan_mode")
				due := false
				if mode == "target_amount" {
					t := floatField(it, "target_total_amount")
					due = t > 0 && floatField(it, "completed_amount") < t
				} else if mode == "target_count" {
					t := int64Field(it, "target_count")
					due = t > 0 && int64Field(it, "completed_count") < t
				} else {
					last := int64Field(it, "last_executed_at")
					intervalDays := int64Field(it, "interval_days")
					if intervalDays <= 0 {
						intervalDays = 7
					}
					due = last == 0 || last+intervalDays*86400*1000 <= now
				}
				if due {
					duePlans = append(duePlans, it)
				}
			}
		}
	}

	phiWarnings := make([]map[string]any, 0, len(maxPhi))
	for pid, safe := range maxPhi {
		name := plantNames[pid]
		if name == "" {
			name = pid
		}
		phiWarnings = append(phiWarnings, map[string]any{
			"plant_id":          pid,
			"plant_name":        name,
			"safe_harvest_date": safe,
		})
	}
	if duePlans == nil {
		duePlans = []map[string]any{}
	}
	a.writeJSON(w, 200, map[string]any{
		"counts":       counts,
		"phi_warnings": phiWarnings,
		"due_plans":    duePlans,
		"server_time":  now,
	})
}

func (a *API) handleAnalytics(w http.ResponseWriter, r *http.Request) {
	all, err := a.store.ListAllRaw()
	if err != nil {
		a.writeErr(w, 500, err.Error())
		return
	}
	q := r.URL.Query()
	plantID := q.Get("plant_id")
	now := time.Now().UTC()
	startMs := time.Date(now.Year(), 1, 1, 0, 0, 0, 0, time.UTC).UnixMilli()
	endMs := now.UnixMilli()
	year := now.Year()

	if v, err := strconv.ParseInt(q.Get("start_ms"), 10, 64); err == nil && v > 0 {
		startMs = v
	}
	if v, err := strconv.ParseInt(q.Get("end_ms"), 10, 64); err == nil && v > 0 {
		endMs = v
	}
	if v, err := strconv.Atoi(q.Get("year")); err == nil && v >= 2000 && v <= 2100 {
		year = v
	}
	res := computeAnalytics(all, plantID, startMs, endMs, year)
	a.writeJSON(w, 200, res)
}

func (a *API) handleCalculator(w http.ResponseWriter, r *http.Request) {
	q := r.URL.Query()
	mode := q.Get("mode")
	water, _ := strconv.ParseFloat(q.Get("water"), 64)
	val, _ := strconv.ParseFloat(q.Get("value"), 64)
	if !isValidPositive(water) || !isValidPositive(val) {
		a.writeJSON(w, 200, map[string]any{"amount": 0, "equivalent": 0})
		return
	}
	if mode == "ppm" {
		a.writeJSON(w, 200, map[string]any{
			"amount":     (val * water) / 1000.0,
			"equivalent": 1000000.0 / val,
		})
		return
	}
	a.writeJSON(w, 200, map[string]any{
		"amount":     (water * 1000.0) / val,
		"equivalent": 1000000.0 / val,
	})
}

func (a *API) enrichApplicationLog(item map[string]any) {
	inputType := strField(item, "input_type")
	inputID := strField(item, "input_id")
	amount := floatField(item, "amount")
	unit := strField(item, "unit")
	water := optFloatField(item, "water_volume_liters")
	density := 1.0
	var phiDays int64
	if inputID != "" {
		if inp, err := a.store.GetByID(inputID); err == nil {
			if strField(item, "input_name_snapshot") == "" {
				item["input_name_snapshot"] = strField(inp, "name")
			}
			if inputType == "macro_fertilizer" || inputType == "micro_fertilizer" {
				if d := floatField(inp, "density_g_per_ml"); isValidPositive(d) {
					density = d
				}
			} else if inputType == "growth_regulator" || inputType == "pesticide" {
				phiDays = int64Field(inp, "safety_interval_days")
			}
		}
	}
	item["resolved_mass_grams"] = resolveMassGrams(amount, unit, density, water)
	appliedAt := int64Field(item, "applied_at")
	if appliedAt == 0 {
		appliedAt = nowMs()
		item["applied_at"] = appliedAt
	}
	if phiDays > 0 {
		item["safe_harvest_date"] = appliedAt + phiDays*86400*1000
	}
}

func (a *API) handleCollection(w http.ResponseWriter, r *http.Request, entityType string) {
	switch r.Method {
	case "GET":
		list, err := a.store.ListByType(entityType, r.URL.Query().Get("include_deleted") == "1")
		if err != nil {
			a.writeErr(w, 500, err.Error())
			return
		}
		a.writeJSON(w, 200, list)
	case "POST":
		item, err := a.readJSON(r)
		if err != nil {
			a.writeErr(w, 400, "无效的 JSON 请求体")
			return
		}
		if entityType == "application_log" {
			a.enrichApplicationLog(item)
			if strField(item, "source") == "" {
				item["source"] = "manual"
			}
		}
		saved, err := a.store.Save(entityType, item)
		if err != nil {
			a.writeErr(w, 500, err.Error())
			return
		}
		log.Printf("[API] 保存 %s: id=%s", entityType, strField(saved, "id"))
		a.writeJSON(w, 201, saved)
	default:
		a.writeErr(w, 405, "Method not allowed")
	}
}

func (a *API) handleItem(w http.ResponseWriter, r *http.Request, entityType, id string) {
	if id == "" {
		a.writeErr(w, 400, "缺少记录 ID")
		return
	}
	switch r.Method {
	case "GET":
		it, err := a.store.GetByID(id)
		if err != nil {
			a.writeErr(w, 404, "未找到记录")
			return
		}
		a.writeJSON(w, 200, it)
	case "PUT":
		item, err := a.readJSON(r)
		if err != nil {
			a.writeErr(w, 400, "无效的 JSON 请求体")
			return
		}
		item["id"] = id
		if entityType == "application_log" {
			a.enrichApplicationLog(item)
		}
		saved, err := a.store.Save(entityType, item)
		if err != nil {
			a.writeErr(w, 500, err.Error())
			return
		}
		a.writeJSON(w, 200, saved)
	case "DELETE":
		// If deleting a check-in application_log, roll back its care plan progress
		if entityType == "application_log" {
			if logItem, err := a.store.GetByID(id); err == nil {
				if cpID := strField(logItem, "care_plan_id"); cpID != "" {
					if plan, err := a.store.GetByID(cpID); err == nil {
						newAmt := floatField(plan, "completed_amount") - floatField(logItem, "amount")
						if newAmt < 0 {
							newAmt = 0
						}
						newCnt := int64Field(plan, "completed_count") - 1
						if newCnt < 0 {
							newCnt = 0
						}
						plan["completed_amount"] = newAmt
						plan["completed_count"] = newCnt
						_, _ = a.store.Save("care_plan", plan)
						log.Printf("[API] 删除记录回滚打卡进度: plan=%s amount=%.2f count=%d", cpID, newAmt, newCnt)
					}
				}
			}
		}
		if err := a.store.SoftDelete(id); err != nil {
			a.writeErr(w, 404, "未找到记录")
			return
		}
		a.writeJSON(w, 200, map[string]any{"deleted": id})
	default:
		a.writeErr(w, 405, "Method not allowed")
	}
}

func (a *API) handleCheckIn(w http.ResponseWriter, r *http.Request) {
	if r.Method != "POST" {
		a.writeErr(w, 405, "Method not allowed")
		return
	}
	body, err := a.readJSON(r)
	if err != nil {
		a.writeErr(w, 400, "无效请求")
		return
	}
	planID := strField(body, "plan_id")
	plan, err := a.store.GetByID(planID)
	if err != nil {
		a.writeErr(w, 404, "打卡方案不存在")
		return
	}
	var plantIDs []string
	_ = json.Unmarshal([]byte(strField(plan, "plant_ids_json")), &plantIDs)
	if len(plantIDs) == 0 {
		if legacy := strField(plan, "plant_id"); legacy != "" {
			plantIDs = []string{legacy}
		}
	}
	if len(plantIDs) == 0 {
		a.writeErr(w, 400, "该方案未关联任何有效植物")
		return
	}
	now := nowMs()
	amt := floatField(plan, "dosage_amount")
	for _, pid := range plantIDs {
		logEntry := map[string]any{
			"plant_id":            pid,
			"care_plan_id":        planID,
			"input_type":          strField(plan, "input_type"),
			"input_id":            strField(plan, "input_id"),
			"input_name_snapshot": strField(plan, "input_name_snapshot"),
			"amount":              amt,
			"unit":                strField(plan, "dosage_unit"),
			"water_volume_liters": plan["water_volume_liters"],
			"applied_at":          now,
			"source":              "check_in",
			"notes":               "打卡方案: " + strField(plan, "title"),
		}
		a.enrichApplicationLog(logEntry)
		_, _ = a.store.Save("application_log", logEntry)
	}
	plan["completed_amount"] = floatField(plan, "completed_amount") + amt*float64(len(plantIDs))
	plan["completed_count"] = int64Field(plan, "completed_count") + 1
	plan["last_executed_at"] = now
	saved, err := a.store.Save("care_plan", plan)
	if err != nil {
		a.writeErr(w, 500, err.Error())
		return
	}
	log.Printf("[CheckIn] 执行打卡: plan=%s plants=%d", planID, len(plantIDs))
	a.writeJSON(w, 200, map[string]any{"plan": saved, "logs_created": len(plantIDs)})
}

func (a *API) handleTankMix(w http.ResponseWriter, r *http.Request) {
	if r.Method != "POST" {
		a.writeErr(w, 405, "Method not allowed")
		return
	}
	body, err := a.readJSON(r)
	if err != nil {
		a.writeErr(w, 400, "无效请求")
		return
	}
	rawPlants, _ := body["plant_ids"].([]any)
	rawItems, _ := body["items"].([]any)
	water := floatField(body, "water_volume_liters")
	appliedAt := int64Field(body, "applied_at")
	if appliedAt == 0 {
		appliedAt = nowMs()
	}
	notes := strField(body, "notes")
	if len(rawPlants) == 0 || len(rawItems) == 0 || !isValidPositive(water) {
		a.writeErr(w, 400, "请填写有效植物、投入品列表及大于 0 的共享兑水量")
		return
	}
	created := 0
	for _, rp := range rawPlants {
		pid, _ := rp.(string)
		if pid == "" {
			continue
		}
		for _, ri := range rawItems {
			im, ok := ri.(map[string]any)
			if !ok {
				continue
			}
			amt := floatField(im, "amount")
			if !isValidPositive(amt) {
				continue
			}
			entry := map[string]any{
				"plant_id":            pid,
				"input_type":          strField(im, "input_type"),
				"input_id":            strField(im, "input_id"),
				"amount":              amt,
				"unit":                strField(im, "unit"),
				"water_volume_liters": water,
				"applied_at":          appliedAt,
				"source":              "tank_mix",
				"notes":               "混配记录: " + notes,
			}
			a.enrichApplicationLog(entry)
			if _, err := a.store.Save("application_log", entry); err == nil {
				created++
			}
		}
	}
	log.Printf("[TankMix] 批量生成 %d 条混配记录", created)
	a.writeJSON(w, 201, map[string]any{"created": created})
}

func (a *API) handlePhotoUpload(w http.ResponseWriter, r *http.Request) {
	if r.Method != "POST" {
		a.writeErr(w, 405, "Method not allowed")
		return
	}
	if err := r.ParseMultipartForm(32 << 20); err != nil {
		a.writeErr(w, 400, "无法解析上传表单")
		return
	}
	file, header, err := r.FormFile("file")
	if err != nil {
		a.writeErr(w, 400, "缺少图片文件")
		return
	}
	defer file.Close()
	data, err := io.ReadAll(file)
	if err != nil {
		a.writeErr(w, 500, err.Error())
		return
	}
	ext := strings.ToLower(filepath.Ext(header.Filename))
	if ext != ".webp" && ext != ".jpg" && ext != ".jpeg" && ext != ".png" {
		ext = ".webp"
	}
	filename := newUUID() + ext
	if err := os.WriteFile(filepath.Join(a.store.ResourcesDir(), filename), data, 0o644); err != nil {
		a.writeErr(w, 500, err.Error())
		return
	}
	sum := sha256.Sum256(data)
	hash := hex.EncodeToString(sum[:])

	tagsRaw := r.FormValue("tags")
	tags := []string{}
	for _, t := range strings.Split(tagsRaw, ",") {
		if tt := strings.TrimSpace(t); tt != "" {
			tags = append(tags, tt)
		}
	}
	tagsJSON, _ := json.Marshal(tags)
	loggedAt := nowMs()
	if ts, err := strconv.ParseInt(r.FormValue("logged_at"), 10, 64); err == nil && ts > 0 {
		loggedAt = ts
	}
	var plantID any
	if pid := strings.TrimSpace(r.FormValue("plant_id")); pid != "" {
		plantID = pid
	}

	item := map[string]any{
		"plant_id":       plantID,
		"logged_at":      loggedAt,
		"caption":        strings.TrimSpace(r.FormValue("caption")),
		"tags_json":      string(tagsJSON),
		"image_filename": filename,
		"image_hash":     hash,
		"image_width":    0,
		"image_height":   0,
	}
	saved, err := a.store.Save("photo_log", item)
	if err != nil {
		a.writeErr(w, 500, err.Error())
		return
	}
	log.Printf("[Photo] 上传图志: %s (%d bytes)", filename, len(data))
	a.writeJSON(w, 201, saved)
}

func (a *API) handleServeResource(w http.ResponseWriter, r *http.Request) {
	name := filepath.Base(strings.TrimPrefix(r.URL.Path, "/api/resources/"))
	if name == "" || name == "." || name == ".." {
		http.NotFound(w, r)
		return
	}
	full := filepath.Join(a.store.ResourcesDir(), name)
	http.ServeFile(w, r, full)
}

func (a *API) handleRecycleBin(w http.ResponseWriter, r *http.Request) {
	all, err := a.store.ListAllRaw()
	if err != nil {
		a.writeErr(w, 500, err.Error())
		return
	}
	deleted := make([]map[string]any, 0)
	for _, it := range all {
		if it["deleted_at"] != nil {
			deleted = append(deleted, it)
		}
	}
	a.writeJSON(w, 200, deleted)
}

func (a *API) handleRestore(w http.ResponseWriter, r *http.Request) {
	if r.Method != "POST" {
		a.writeErr(w, 405, "Method not allowed")
		return
	}
	body, err := a.readJSON(r)
	if err != nil {
		a.writeErr(w, 400, "无效请求")
		return
	}
	if err := a.store.Restore(strField(body, "id")); err != nil {
		a.writeErr(w, 404, "未找到记录")
		return
	}
	a.writeJSON(w, 200, map[string]any{"restored": strField(body, "id")})
}

func (a *API) handlePurge(w http.ResponseWriter, r *http.Request) {
	if r.Method != "POST" {
		a.writeErr(w, 405, "Method not allowed")
		return
	}
	body, err := a.readJSON(r)
	if err != nil {
		a.writeErr(w, 400, "无效请求")
		return
	}
	if err := a.store.Purge(strField(body, "id")); err != nil {
		a.writeErr(w, 404, "未找到记录")
		return
	}
	a.writeJSON(w, 200, map[string]any{"purged": strField(body, "id")})
}

func (a *API) handleExportJSON(w http.ResponseWriter, r *http.Request) {
	all, err := a.store.ListAllRaw()
	if err != nil {
		a.writeErr(w, 500, err.Error())
		return
	}
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.Header().Set("Content-Disposition", `attachment; filename="agro_log_backup.json"`)
	enc := json.NewEncoder(w)
	enc.SetIndent("", "  ")
	_ = enc.Encode(all)
}

func (a *API) handleExportCSV(w http.ResponseWriter, r *http.Request) {
	csvStr, err := a.store.ExportCSV()
	if err != nil {
		a.writeErr(w, 500, err.Error())
		return
	}
	w.Header().Set("Content-Type", "text/csv; charset=utf-8")
	w.Header().Set("Content-Disposition", `attachment; filename="agro_log_applications.csv"`)
	_, _ = w.Write([]byte(csvStr))
}

func (a *API) handleImportJSON(w http.ResponseWriter, r *http.Request) {
	if r.Method != "POST" {
		a.writeErr(w, 405, "Method not allowed")
		return
	}
	var items []map[string]any
	if err := json.NewDecoder(r.Body).Decode(&items); err != nil {
		a.writeErr(w, 400, "备份文件必须是有效的 JSON 数组")
		return
	}
	imported, skipped := 0, 0
	for _, it := range items {
		typ := strField(it, "type_")
		if typ == "" {
			skipped++
			continue
		}
		if _, err := a.store.Save(typ, it); err != nil {
			skipped++
			continue
		}
		imported++
	}
	log.Printf("[Backup] JSON 导入完成: imported=%d skipped=%d", imported, skipped)
	a.writeJSON(w, 200, map[string]any{"imported": imported, "skipped": skipped})
}
