package models

import (
	"database/sql/driver"
	"encoding/json"
)

// WholesalePriceTier 商品批发价阶梯。
// MinQuantity 表示购买数量达到该值时，UnitPrice 作为每件成交价参与下单计价。
type WholesalePriceTier struct {
	MinQuantity int   `json:"min_quantity"`
	UnitPrice   Money `json:"unit_price"`
}

// WholesalePriceTiers 商品批发价阶梯列表。
type WholesalePriceTiers []WholesalePriceTier

// Value 实现 driver.Valuer 接口。
func (w WholesalePriceTiers) Value() (driver.Value, error) {
	if w == nil {
		return nil, nil
	}
	return json.Marshal(w)
}

// Scan 实现 sql.Scanner 接口。
// 兼容两种驱动返回: PostgreSQL/MySQL 返回 []byte, SQLite 返回 string
func (w *WholesalePriceTiers) Scan(value interface{}) error {
	if value == nil {
		*w = WholesalePriceTiers{}
		return nil
	}
	var bytes []byte
	switch v := value.(type) {
	case []byte:
		bytes = v
	case string:
		bytes = []byte(v)
	default:
		*w = WholesalePriceTiers{}
		return nil
	}
	if len(bytes) == 0 {
		*w = WholesalePriceTiers{}
		return nil
	}
	return json.Unmarshal(bytes, w)
}
