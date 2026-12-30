package main

import (
	"encoding/json"
	"math"
	"sort"
	"strings"
	"time"
)

// Exact atomic mass conversion ratios matching Flutter NutrientConstants.
const (
	p2o5ToP = 0.43642
	k2oToK  = 0.83015
	caoToCa = 0.71469
	mgoToMg = 0.60304
)

var builtInElementSymbols = map[string]string{
	"ca": "Ca", "mg": "Mg", "s": "S", "si": "Si",
	"fe": "Fe", "mn": "Mn", "zn": "Zn", "cu": "Cu",
	"b": "B", "mo": "Mo", "cl": "Cl", "ni": "Ni",
	"co": "Co", "se": "Se",
}

func isValidPositive(v float64) bool {
	return !math.IsNaN(v) && !math.IsInf(v, 0) && v > 0
}

func clampPercent(v float64) float64 {
	if math.IsNaN(v) || math.IsInf(v, 0) {
		return 0
	}
	if v < 0 {
		return 0
	}
	if v > 100 {
		return 100
	}
	return v
}

func normalizeElementSymbol(raw string) string {
	trimmed := strings.TrimSpace(raw)
	if canon, ok := builtInElementSymbols[strings.ToLower(trimmed)]; ok {
		return canon
	}
	return trimmed
}

type NutrientSummary struct {
	TotalFertilizerG float64            `json:"total_fertilizer_g"`
	MacroFertilizerG float64            `json:"macro_fertilizer_g"`
	MicroFertilizerG float64            `json:"micro_fertilizer_g"`
	NG               float64            `json:"n_g"`
	P2O5G            float64            `json:"p2o5_g"`
	K2OG             float64            `json:"k2o_g"`
	PElementalG      float64            `json:"p_elemental_g"`
	KElementalG      float64            `json:"k_elemental_g"`
	MicroElementsG   map[string]float64 `json:"micro_elements_g"`
}

func newNutrientSummary() NutrientSummary {
	return NutrientSummary{MicroElementsG: make(map[string]float64)}
}

func (a *NutrientSummary) Add(b NutrientSummary) {
	if a.MicroElementsG == nil {
		a.MicroElementsG = make(map[string]float64)
	}
	a.TotalFertilizerG += b.TotalFertilizerG
	a.MacroFertilizerG += b.MacroFertilizerG
	a.MicroFertilizerG += b.MicroFertilizerG
	a.NG += b.NG
	a.P2O5G += b.P2O5G
	a.K2OG += b.K2OG
	a.PElementalG += b.PElementalG
	a.KElementalG += b.KElementalG
	for k, v := range b.MicroElementsG {
		if math.IsNaN(v) || math.IsInf(v, 0) {
			continue
		}
		nk := normalizeElementSymbol(k)
		a.MicroElementsG[nk] += v
	}
}

func resolveMassGrams(amount float64, unit string, densityGPerMl float64, waterLiters *float64) float64 {
	if !isValidPositive(amount) {
		return 0
	}
	safeDensity := 1.0
	if isValidPositive(densityGPerMl) {
		safeDensity = densityGPerMl
	}
	switch strings.ToLower(strings.TrimSpace(unit)) {
	case "g":
		return amount
	case "kg":
		return amount * 1000.0
	case "mg":
		return amount / 1000.0
	case "ml":
		return amount * safeDensity
	case "l":
		return amount * 1000.0 * safeDensity
	case "ratio", "倍", "dilution":
		if waterLiters == nil || !isValidPositive(*waterLiters) {
			return 0
		}
		return ((*waterLiters * 1000.0) / amount) * safeDensity
	case "ppm":
		if waterLiters == nil || !isValidPositive(*waterLiters) {
			return 0
		}
		return (amount * *waterLiters) / 1000.0
	default:
		return amount
	}
}

func parsePercentMap(jsonStr string) map[string]float64 {
	res := make(map[string]float64)
	if strings.TrimSpace(jsonStr) == "" {
		return res
	}
	var raw map[string]any
	if err := json.Unmarshal([]byte(jsonStr), &raw); err != nil {
		return res
	}
	for k, v := range raw {
		switch tv := v.(type) {
		case float64:
			if isValidPositive(tv) {
				res[normalizeElementSymbol(k)] += tv
			}
		case int:
			if tv > 0 {
				res[normalizeElementSymbol(k)] += float64(tv)
			}
		}
	}
	return res
}

func calculateMacro(massGrams, nPct, pPct, kPct float64, extraMicro map[string]float64) NutrientSummary {
	if !isValidPositive(massGrams) {
		return newNutrientSummary()
	}
	nG := massGrams * (clampPercent(nPct) / 100.0)
	p2o5G := massGrams * (clampPercent(pPct) / 100.0)
	k2oG := massGrams * (clampPercent(kPct) / 100.0)
	micro := make(map[string]float64)
	for k, v := range extraMicro {
		if isValidPositive(v) {
			micro[normalizeElementSymbol(k)] += massGrams * (clampPercent(v) / 100.0)
		}
	}
	return NutrientSummary{
		TotalFertilizerG: massGrams,
		MacroFertilizerG: massGrams,
		MicroFertilizerG: 0,
		NG:               nG,
		P2O5G:            p2o5G,
		K2OG:             k2oG,
		PElementalG:      p2o5G * p2o5ToP,
		KElementalG:      k2oG * k2oToK,
		MicroElementsG:   micro,
	}
}

func calculateMicro(massGrams float64, elementPercents map[string]float64, nPct, pPct, kPct float64) NutrientSummary {
	if !isValidPositive(massGrams) {
		return newNutrientSummary()
	}
	nG := massGrams * (clampPercent(nPct) / 100.0)
	p2o5G := massGrams * (clampPercent(pPct) / 100.0)
	k2oG := massGrams * (clampPercent(kPct) / 100.0)
	micro := make(map[string]float64)
	for k, v := range elementPercents {
		if isValidPositive(v) {
			micro[normalizeElementSymbol(k)] += massGrams * (clampPercent(v) / 100.0)
		}
	}
	return NutrientSummary{
		TotalFertilizerG: massGrams,
		MacroFertilizerG: 0,
		MicroFertilizerG: massGrams,
		NG:               nG,
		P2O5G:            p2o5G,
		K2OG:             k2oG,
		PElementalG:      p2o5G * p2o5ToP,
		KElementalG:      k2oG * k2oToK,
		MicroElementsG:   micro,
	}
}

type MonthlyNutrientPoint struct {
	MonthKey string          `json:"month_key"`
	Label    string          `json:"label"`
	Summary  NutrientSummary `json:"summary"`
}

type AnnualPlantTotal struct {
	PlantID   string          `json:"plant_id"`
	PlantName string          `json:"plant_name"`
	Summary   NutrientSummary `json:"summary"`
}

type AnalyticsResponse struct {
	Summary           NutrientSummary        `json:"summary"`
	MonthlyTrend      []MonthlyNutrientPoint `json:"monthly_trend"`
	AnnualPlantTotals []AnnualPlantTotal     `json:"annual_plant_totals"`
	RawLogs           []map[string]any       `json:"raw_logs"`
}

func computeAnalytics(all []map[string]any, plantID string, startMs, endMs int64, year int) AnalyticsResponse {
	macros := make(map[string]map[string]any)
	micros := make(map[string]map[string]any)
	plantNames := make(map[string]string)
	var rawLogs []map[string]any

	for _, item := range all {
		typ := strField(item, "type_")
		id := strField(item, "id")
		deleted := item["deleted_at"] != nil
		switch typ {
		case "macro_fertilizer":
			macros[id] = item // include soft-deleted for historical accuracy
		case "micro_fertilizer":
			micros[id] = item
		case "plant":
			if !deleted {
				plantNames[id] = strField(item, "name")
			}
		case "application_log":
			if !deleted {
				rawLogs = append(rawLogs, item)
			}
		}
	}

	sort.Slice(rawLogs, func(i, j int) bool {
		return int64Field(rawLogs[i], "applied_at") > int64Field(rawLogs[j], "applied_at")
	})

	summarize := func(logs []map[string]any) NutrientSummary {
		total := newNutrientSummary()
		for _, log := range logs {
			mass := floatField(log, "resolved_mass_grams")
			typ := strField(log, "input_type")
			iid := strField(log, "input_id")
			if typ == "macro_fertilizer" {
				if f, ok := macros[iid]; ok {
					extra := parsePercentMap(strField(f, "extra_micro_json"))
					total.Add(calculateMacro(mass, floatField(f, "n_percent"), floatField(f, "p2o5_percent"), floatField(f, "k2o_percent"), extra))
				}
			} else if typ == "micro_fertilizer" {
				if f, ok := micros[iid]; ok {
					elems := parsePercentMap(strField(f, "elements_json"))
					total.Add(calculateMicro(mass, elems, floatField(f, "n_percent"), floatField(f, "p2o5_percent"), floatField(f, "k2o_percent")))
				}
			}
		}
		return total
	}

	var rangedLogs []map[string]any
	var scopedLogs []map[string]any
	for _, log := range rawLogs {
		ts := int64Field(log, "applied_at")
		if ts >= startMs && ts <= endMs {
			rangedLogs = append(rangedLogs, log)
			if plantID == "" || strField(log, "plant_id") == plantID {
				scopedLogs = append(scopedLogs, log)
			}
		}
	}

	summary := summarize(scopedLogs)

	grouped := make(map[string][]map[string]any)
	startTime := time.UnixMilli(startMs).UTC()
	endTime := time.UnixMilli(endMs).UTC()
	cursor := time.Date(startTime.Year(), startTime.Month(), 1, 0, 0, 0, 0, time.UTC)
	endMonth := time.Date(endTime.Year(), endTime.Month(), 1, 0, 0, 0, 0, time.UTC)
	for !cursor.After(endMonth) {
		key := cursor.Format("2006-01")
		grouped[key] = []map[string]any{}
		cursor = cursor.AddDate(0, 1, 0)
	}
	for _, log := range scopedLogs {
		dt := time.UnixMilli(int64Field(log, "applied_at")).UTC()
		key := dt.Format("2006-01")
		grouped[key] = append(grouped[key], log)
	}
	keys := make([]string, 0, len(grouped))
	for k := range grouped {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	monthly := make([]MonthlyNutrientPoint, 0, len(keys))
	for _, k := range keys {
		t, err := time.Parse("2006-01", k)
		label := k
		if err == nil {
			label = t.Format("1月")
		}
		monthly = append(monthly, MonthlyNutrientPoint{
			MonthKey: k,
			Label:    label,
			Summary:  summarize(grouped[k]),
		})
	}

	yearStart := time.Date(year, 1, 1, 0, 0, 0, 0, time.UTC).UnixMilli()
	yearEnd := time.Date(year, 12, 31, 23, 59, 59, 999000000, time.UTC).UnixMilli()
	byPlant := make(map[string][]map[string]any)
	for _, log := range rawLogs {
		typ := strField(log, "input_type")
		ts := int64Field(log, "applied_at")
		if (typ == "macro_fertilizer" || typ == "micro_fertilizer") && ts >= yearStart && ts <= yearEnd {
			pid := strField(log, "plant_id")
			byPlant[pid] = append(byPlant[pid], log)
		}
	}
	annual := make([]AnnualPlantTotal, 0, len(byPlant))
	for pid, logs := range byPlant {
		name := plantNames[pid]
		if name == "" {
			name = "未知植物"
		}
		annual = append(annual, AnnualPlantTotal{
			PlantID:   pid,
			PlantName: name,
			Summary:   summarize(logs),
		})
	}
	sort.Slice(annual, func(i, j int) bool {
		return annual[i].Summary.TotalFertilizerG > annual[j].Summary.TotalFertilizerG
	})

	if rangedLogs == nil {
		rangedLogs = []map[string]any{}
	}
	return AnalyticsResponse{
		Summary:           summary,
		MonthlyTrend:      monthly,
		AnnualPlantTotals: annual,
		RawLogs:           rangedLogs,
	}
}
