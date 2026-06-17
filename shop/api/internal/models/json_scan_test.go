package models

import "testing"

// TestScanStringCompat 防回归: SQLite 驱动返回 string 时, 自定义 JSON 类型也要能解析
func TestScanStringCompat(t *testing.T) {
	// StringArray
	var sa StringArray
	if err := sa.Scan(`["/uploads/a.jpg","/uploads/b.jpg"]`); err != nil {
		t.Fatalf("StringArray.Scan(string) err: %v", err)
	}
	if len(sa) != 2 {
		t.Fatalf("StringArray string scan: got %d, want 2", len(sa))
	}
	// []byte 也要继续支持
	var sa2 StringArray
	_ = sa2.Scan([]byte(`["x"]`))
	if len(sa2) != 1 {
		t.Fatalf("StringArray bytes scan: got %d, want 1", len(sa2))
	}

	// JSON
	var j JSON
	if err := j.Scan(`{"zh-CN":"测试"}`); err != nil {
		t.Fatalf("JSON.Scan(string) err: %v", err)
	}
	if j["zh-CN"] != "测试" {
		t.Fatalf("JSON string scan failed: %+v", j)
	}

	// WholesalePriceTiers
	var w WholesalePriceTiers
	if err := w.Scan(`[{"min_quantity":10,"unit_price":"9.9"}]`); err != nil {
		t.Fatalf("WholesalePriceTiers.Scan(string) err: %v", err)
	}
	if len(w) != 1 {
		t.Fatalf("WholesalePriceTiers string scan: got %d, want 1", len(w))
	}
	if w[0].MinQuantity != 10 || w[0].UnitPrice.String() != "9.90" {
		t.Fatalf("WholesalePriceTiers value scan failed: %+v", w[0])
	}

	// UintArray (member_levels 等 type:json 列)
	var u UintArray
	if err := u.Scan(`[1,2,3]`); err != nil {
		t.Fatalf("UintArray.Scan(string) err: %v", err)
	}
	if len(u) != 3 {
		t.Fatalf("UintArray string scan: got %d, want 3", len(u))
	}
}
