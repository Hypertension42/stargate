package service

import (
	"time"

	"github.com/dujiao-next/internal/constants"
	"github.com/shopspring/decimal"
	"gorm.io/gorm"
)

// LeaderboardService 封神榜统计服务
// 基于已支付订单, 统计某一天的若干"榜首"数据, 公开展示用于激励。
type LeaderboardService struct {
	db *gorm.DB
}

// NewLeaderboardService 创建封神榜服务
func NewLeaderboardService(db *gorm.DB) *LeaderboardService {
	return &LeaderboardService{db: db}
}

// LeaderboardEntry 榜单单条记录
type LeaderboardEntry struct {
	UserID      uint    `json:"user_id"`
	DisplayName string  `json:"display_name"` // 已脱敏
	Amount      float64 `json:"amount"`       // 金额类榜单的值(元)
	Count       int64   `json:"count"`        // 数量类榜单的值(单)
	OrderNo     string  `json:"order_no,omitempty"`
	PaidAt      *string `json:"paid_at,omitempty"`
}

// DailyLeaderboard 每日封神榜聚合结果
type DailyLeaderboard struct {
	Date            string            `json:"date"`             // YYYY-MM-DD
	TopSales        *LeaderboardEntry `json:"top_sales"`        // 销售额最高
	TopOrderCount   *LeaderboardEntry `json:"top_order_count"`  // 出单数量最多
	TopSingleAmount *LeaderboardEntry `json:"top_single_amount"`// 单笔金额最大
	FirstOrder      *LeaderboardEntry `json:"first_order"`      // 当日第一个出单
}

// leaderboardPaidStatuses 计入榜单的订单状态(已支付且未整单取消/退款)
func leaderboardPaidStatuses() []string {
	return []string{
		constants.OrderStatusPaid,
		constants.OrderStatusFulfilling,
		constants.OrderStatusPartiallyDelivered,
		constants.OrderStatusPartiallyRefunded,
		constants.OrderStatusDelivered,
		constants.OrderStatusCompleted,
	}
}

// dayRange 返回某日期的 [起, 止) 时间区间(本地时区)
func dayRange(day time.Time) (time.Time, time.Time) {
	start := time.Date(day.Year(), day.Month(), day.Day(), 0, 0, 0, 0, day.Location())
	return start, start.AddDate(0, 0, 1)
}

// GetDailyLeaderboard 计算指定日期(默认今天)的封神榜
func (s *LeaderboardService) GetDailyLeaderboard(day time.Time) (*DailyLeaderboard, error) {
	start, end := dayRange(day)
	statuses := leaderboardPaidStatuses()
	result := &DailyLeaderboard{Date: start.Format("2006-01-02")}

	// 仅统计注册用户(user_id > 0), 游客订单不计入榜单
	baseWhere := func(q *gorm.DB) *gorm.DB {
		return q.Table("orders").
			Where("user_id > 0").
			Where("status IN ?", statuses).
			Where("paid_at >= ? AND paid_at < ?", start, end)
	}

	// ① 销售额最高: SUM(total_amount) GROUP BY user_id 取 Top1
	{
		var row struct {
			UserID uint
			Total  decimal.Decimal
		}
		err := baseWhere(s.db).
			Select("user_id, COALESCE(SUM(total_amount),0) AS total").
			Group("user_id").
			Order("total DESC").
			Limit(1).
			Scan(&row).Error
		if err != nil {
			return nil, err
		}
		if row.UserID > 0 && row.Total.GreaterThan(decimal.Zero) {
			amt, _ := row.Total.Round(2).Float64()
			result.TopSales = &LeaderboardEntry{
				UserID:      row.UserID,
				DisplayName: s.resolveDisplayName(row.UserID),
				Amount:      amt,
			}
		}
	}

	// ② 出单数量最多: COUNT(*) GROUP BY user_id 取 Top1
	{
		var row struct {
			UserID uint
			Cnt    int64
		}
		err := baseWhere(s.db).
			Select("user_id, COUNT(*) AS cnt").
			Group("user_id").
			Order("cnt DESC").
			Limit(1).
			Scan(&row).Error
		if err != nil {
			return nil, err
		}
		if row.UserID > 0 && row.Cnt > 0 {
			result.TopOrderCount = &LeaderboardEntry{
				UserID:      row.UserID,
				DisplayName: s.resolveDisplayName(row.UserID),
				Count:       row.Cnt,
			}
		}
	}

	// ③ 单笔金额最大: 单条订单 total_amount 最大
	{
		var row struct {
			UserID  uint
			OrderNo string
			Total   decimal.Decimal
		}
		err := baseWhere(s.db).
			Select("user_id, order_no, total_amount AS total").
			Order("total_amount DESC").
			Limit(1).
			Scan(&row).Error
		if err != nil {
			return nil, err
		}
		if row.UserID > 0 && row.Total.GreaterThan(decimal.Zero) {
			amt, _ := row.Total.Round(2).Float64()
			result.TopSingleAmount = &LeaderboardEntry{
				UserID:      row.UserID,
				DisplayName: s.resolveDisplayName(row.UserID),
				Amount:      amt,
				OrderNo:     row.OrderNo,
			}
		}
	}

	// ④ 当日第一个出单: paid_at 最早
	{
		var row struct {
			UserID  uint
			OrderNo string
			PaidAt  *time.Time
		}
		err := baseWhere(s.db).
			Select("user_id, order_no, paid_at").
			Order("paid_at ASC").
			Limit(1).
			Scan(&row).Error
		if err != nil {
			return nil, err
		}
		if row.UserID > 0 {
			entry := &LeaderboardEntry{
				UserID:      row.UserID,
				DisplayName: s.resolveDisplayName(row.UserID),
				OrderNo:     row.OrderNo,
			}
			if row.PaidAt != nil {
				ts := row.PaidAt.Format("15:04:05")
				entry.PaidAt = &ts
			}
			result.FirstOrder = entry
		}
	}

	return result, nil
}

// resolveDisplayName 取用户展示名并脱敏(优先昵称, 否则脱敏邮箱)
func (s *LeaderboardService) resolveDisplayName(userID uint) string {
	var user struct {
		DisplayName string
		Email       string
	}
	if err := s.db.Table("users").
		Select("display_name, email").
		Where("id = ?", userID).
		Scan(&user).Error; err != nil {
		return "神秘用户"
	}
	if user.DisplayName != "" {
		return maskName(user.DisplayName)
	}
	return maskEmail(user.Email)
}

// maskName 昵称脱敏: 保留首字符, 其余用 * (至少2位)
func maskName(name string) string {
	runes := []rune(name)
	if len(runes) <= 1 {
		return name + "**"
	}
	if len(runes) == 2 {
		return string(runes[0]) + "*"
	}
	return string(runes[0]) + "**" + string(runes[len(runes)-1])
}

// maskEmail 邮箱脱敏: 保留首字符 + 域名
func maskEmail(email string) string {
	if email == "" {
		return "神秘用户"
	}
	at := -1
	for i, c := range email {
		if c == '@' {
			at = i
			break
		}
	}
	if at <= 0 {
		return maskName(email)
	}
	local := email[:at]
	domain := email[at:]
	if len(local) <= 1 {
		return local + "***" + domain
	}
	return string(local[0]) + "***" + domain
}
