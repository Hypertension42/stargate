package service

import (
	"fmt"
	"math"
	"sort"
	"strings"

	"github.com/dujiao-next/internal/constants"
	"github.com/dujiao-next/internal/models"
)

const (
	affiliateCommissionRateMin       = 0
	affiliateCommissionRateMax       = 100
	affiliateConfirmDaysMin          = 0
	affiliateConfirmDaysMax          = 3650
	affiliateMinWithdrawAmountMin    = 0
	affiliateWithdrawChannelsMaxSize = 20
	affiliateWithdrawChannelMaxRune  = 50
	affiliateCommissionTiersMaxSize  = 10
)

// AffiliateCommissionTier 阶梯分佣档位
// 含义: 当分销员"历史累计分佣基数" >= MinPerformance 时, 适用 RatePercent 比例。
// 采用"全额套用当前档"(非分段累进): 达到某档后, 整笔订单按该档比例计佣。
type AffiliateCommissionTier struct {
	MinPerformance float64 `json:"min_performance"` // 累计业绩门槛(分佣基数累计, 元)
	RatePercent    float64 `json:"rate_percent"`    // 该档佣金比例(百分比)
}

// AffiliateSetting 推广返利配置
type AffiliateSetting struct {
	Enabled           bool                      `json:"enabled"`
	CommissionRate    float64                   `json:"commission_rate"` // 阶梯关闭时的固定比例(向后兼容)
	TieredEnabled     bool                      `json:"tiered_enabled"`  // 是否启用阶梯分佣
	CommissionTiers   []AffiliateCommissionTier `json:"commission_tiers"`
	ConfirmDays       int                       `json:"confirm_days"`
	MinWithdrawAmount float64                   `json:"min_withdraw_amount"`
	WithdrawChannels  []string                  `json:"withdraw_channels"`
}

// AffiliateDefaultTiers 老板设定的默认阶梯: <1000→30%, ≥1000→35%, ≥5000→40%
func AffiliateDefaultTiers() []AffiliateCommissionTier {
	return []AffiliateCommissionTier{
		{MinPerformance: 0, RatePercent: 30},
		{MinPerformance: 1000, RatePercent: 35},
		{MinPerformance: 5000, RatePercent: 40},
	}
}

// AffiliateDefaultSetting 默认推广返利配置
func AffiliateDefaultSetting() AffiliateSetting {
	return NormalizeAffiliateSetting(AffiliateSetting{
		Enabled:           false,
		CommissionRate:    30,
		TieredEnabled:     true,
		CommissionTiers:   AffiliateDefaultTiers(),
		ConfirmDays:       0,
		MinWithdrawAmount: 0,
		WithdrawChannels:  []string{},
	})
}

// ResolveRate 根据历史累计业绩解析适用的佣金比例(百分比)
// tiered 关闭时返回固定 CommissionRate; 开启时返回"门槛 <= performance 的最高档"比例。
func (setting AffiliateSetting) ResolveRate(cumulativePerformance float64) float64 {
	if !setting.TieredEnabled || len(setting.CommissionTiers) == 0 {
		return setting.CommissionRate
	}
	rate := 0.0
	matchedMin := -1.0
	for _, tier := range setting.CommissionTiers {
		if cumulativePerformance >= tier.MinPerformance && tier.MinPerformance >= matchedMin {
			matchedMin = tier.MinPerformance
			rate = tier.RatePercent
		}
	}
	return rate
}

// NormalizeAffiliateSetting 归一化推广返利配置
func NormalizeAffiliateSetting(setting AffiliateSetting) AffiliateSetting {
	setting.CommissionRate = roundAffiliateDecimal(setting.CommissionRate)
	if setting.CommissionRate < affiliateCommissionRateMin {
		setting.CommissionRate = affiliateCommissionRateMin
	}
	if setting.CommissionRate > affiliateCommissionRateMax {
		setting.CommissionRate = affiliateCommissionRateMax
	}

	setting.CommissionTiers = normalizeAffiliateTiers(setting.CommissionTiers)

	if setting.ConfirmDays < affiliateConfirmDaysMin {
		setting.ConfirmDays = affiliateConfirmDaysMin
	}
	if setting.ConfirmDays > affiliateConfirmDaysMax {
		setting.ConfirmDays = affiliateConfirmDaysMax
	}

	setting.MinWithdrawAmount = roundAffiliateDecimal(setting.MinWithdrawAmount)
	if setting.MinWithdrawAmount < affiliateMinWithdrawAmountMin {
		setting.MinWithdrawAmount = affiliateMinWithdrawAmountMin
	}

	setting.WithdrawChannels = normalizeAffiliateWithdrawChannels(setting.WithdrawChannels)
	return setting
}

// normalizeAffiliateTiers 归一化阶梯: 按门槛升序排序, 去重门槛, 裁剪越界比例
func normalizeAffiliateTiers(tiers []AffiliateCommissionTier) []AffiliateCommissionTier {
	if len(tiers) == 0 {
		return []AffiliateCommissionTier{}
	}
	result := make([]AffiliateCommissionTier, 0, len(tiers))
	seen := make(map[float64]struct{}, len(tiers))
	for _, tier := range tiers {
		minPerf := roundAffiliateDecimal(tier.MinPerformance)
		if minPerf < 0 {
			minPerf = 0
		}
		rate := roundAffiliateDecimal(tier.RatePercent)
		if rate < affiliateCommissionRateMin {
			rate = affiliateCommissionRateMin
		}
		if rate > affiliateCommissionRateMax {
			rate = affiliateCommissionRateMax
		}
		if _, ok := seen[minPerf]; ok {
			continue
		}
		seen[minPerf] = struct{}{}
		result = append(result, AffiliateCommissionTier{MinPerformance: minPerf, RatePercent: rate})
		if len(result) >= affiliateCommissionTiersMaxSize {
			break
		}
	}
	sort.Slice(result, func(i, j int) bool {
		return result[i].MinPerformance < result[j].MinPerformance
	})
	return result
}

// ValidateAffiliateSetting 校验推广返利配置
func ValidateAffiliateSetting(setting AffiliateSetting) error {
	normalized := NormalizeAffiliateSetting(setting)
	if normalized.CommissionRate < affiliateCommissionRateMin || normalized.CommissionRate > affiliateCommissionRateMax {
		return fmt.Errorf("%w: 返利比例必须在 0-100 之间", ErrAffiliateConfigInvalid)
	}
	if normalized.TieredEnabled {
		if len(normalized.CommissionTiers) == 0 {
			return fmt.Errorf("%w: 启用阶梯分佣时至少需要一个档位", ErrAffiliateConfigInvalid)
		}
		hasZeroBase := false
		for _, tier := range normalized.CommissionTiers {
			if tier.MinPerformance == 0 {
				hasZeroBase = true
			}
			if tier.RatePercent < affiliateCommissionRateMin || tier.RatePercent > affiliateCommissionRateMax {
				return fmt.Errorf("%w: 阶梯比例必须在 0-100 之间", ErrAffiliateConfigInvalid)
			}
		}
		if !hasZeroBase {
			return fmt.Errorf("%w: 阶梯必须包含一个门槛为 0 的起始档", ErrAffiliateConfigInvalid)
		}
	}
	if normalized.ConfirmDays < affiliateConfirmDaysMin || normalized.ConfirmDays > affiliateConfirmDaysMax {
		return fmt.Errorf("%w: 佣金确认天数必须在 0-3650 之间", ErrAffiliateConfigInvalid)
	}
	if normalized.MinWithdrawAmount < affiliateMinWithdrawAmountMin {
		return fmt.Errorf("%w: 最低提现金额不能小于 0", ErrAffiliateConfigInvalid)
	}
	return nil
}

// AffiliateSettingToMap 将推广返利配置转换为 settings 存储结构
func AffiliateSettingToMap(setting AffiliateSetting) map[string]interface{} {
	normalized := NormalizeAffiliateSetting(setting)
	tiers := make([]map[string]interface{}, 0, len(normalized.CommissionTiers))
	for _, tier := range normalized.CommissionTiers {
		tiers = append(tiers, map[string]interface{}{
			"min_performance": tier.MinPerformance,
			"rate_percent":    tier.RatePercent,
		})
	}
	return map[string]interface{}{
		"enabled":             normalized.Enabled,
		"commission_rate":     normalized.CommissionRate,
		"tiered_enabled":      normalized.TieredEnabled,
		"commission_tiers":    tiers,
		"confirm_days":        normalized.ConfirmDays,
		"min_withdraw_amount": normalized.MinWithdrawAmount,
		"withdraw_channels":   cloneStringSlice(normalized.WithdrawChannels),
	}
}

func affiliateSettingFromJSON(raw models.JSON, fallback AffiliateSetting) AffiliateSetting {
	result := fallback

	if enabledRaw, ok := raw["enabled"]; ok {
		result.Enabled = parseSettingBool(enabledRaw)
	}
	if rateRaw, ok := raw["commission_rate"]; ok {
		if parsed, err := parseSettingFloat(rateRaw); err == nil {
			result.CommissionRate = parsed
		}
	}
	if tieredRaw, ok := raw["tiered_enabled"]; ok {
		result.TieredEnabled = parseSettingBool(tieredRaw)
	}
	if tiersRaw, ok := raw["commission_tiers"]; ok {
		result.CommissionTiers = parseAffiliateTiers(tiersRaw)
	}
	if confirmDaysRaw, ok := raw["confirm_days"]; ok {
		if parsed, err := parseSettingInt(confirmDaysRaw); err == nil {
			result.ConfirmDays = parsed
		}
	}
	if minWithdrawRaw, ok := raw["min_withdraw_amount"]; ok {
		if parsed, err := parseSettingFloat(minWithdrawRaw); err == nil {
			result.MinWithdrawAmount = parsed
		}
	}
	if channelsRaw, ok := raw["withdraw_channels"]; ok {
		result.WithdrawChannels = normalizeSettingStringList(channelsRaw)
	}

	return NormalizeAffiliateSetting(result)
}

// parseAffiliateTiers 从 settings JSON 中解析阶梯列表
// 兼容多种来源类型: JSON 反序列化得到 []interface{}, 内部 ToMap 得到 []map[string]interface{}
func parseAffiliateTiers(raw interface{}) []AffiliateCommissionTier {
	// 统一成 []interface{} 再逐项解析
	var items []interface{}
	switch v := raw.(type) {
	case []interface{}:
		items = v
	case []map[string]interface{}:
		items = make([]interface{}, 0, len(v))
		for _, m := range v {
			items = append(items, m)
		}
	case []AffiliateCommissionTier:
		// 已是目标类型, 直接返回副本
		result := make([]AffiliateCommissionTier, len(v))
		copy(result, v)
		return result
	default:
		return []AffiliateCommissionTier{}
	}

	result := make([]AffiliateCommissionTier, 0, len(items))
	for _, item := range items {
		obj, ok := item.(map[string]interface{})
		if !ok {
			continue
		}
		tier := AffiliateCommissionTier{}
		if v, err := parseSettingFloat(obj["min_performance"]); err == nil {
			tier.MinPerformance = v
		}
		if v, err := parseSettingFloat(obj["rate_percent"]); err == nil {
			tier.RatePercent = v
		}
		result = append(result, tier)
	}
	return result
}

func normalizeAffiliateSettingMap(value map[string]interface{}) models.JSON {
	setting := affiliateSettingFromJSON(models.JSON(value), AffiliateDefaultSetting())
	return models.JSON(AffiliateSettingToMap(setting))
}

// GetAffiliateSetting 获取推广返利设置（优先 settings，空时回退默认）
func (s *SettingService) GetAffiliateSetting() (AffiliateSetting, error) {
	fallback := AffiliateDefaultSetting()
	if s == nil {
		return fallback, nil
	}

	value, err := s.GetByKey(constants.SettingKeyAffiliateConfig)
	if err != nil {
		return fallback, err
	}
	if value == nil {
		return fallback, nil
	}
	return affiliateSettingFromJSON(value, fallback), nil
}

// UpdateAffiliateSetting 更新推广返利设置
func (s *SettingService) UpdateAffiliateSetting(setting AffiliateSetting) (AffiliateSetting, error) {
	normalized := NormalizeAffiliateSetting(setting)
	if err := ValidateAffiliateSetting(normalized); err != nil {
		return AffiliateDefaultSetting(), err
	}
	if _, err := s.Update(constants.SettingKeyAffiliateConfig, AffiliateSettingToMap(normalized)); err != nil {
		return AffiliateDefaultSetting(), err
	}
	return normalized, nil
}

func roundAffiliateDecimal(value float64) float64 {
	return math.Round(value*100) / 100
}

func normalizeAffiliateWithdrawChannels(channels []string) []string {
	if len(channels) == 0 {
		return []string{}
	}

	result := make([]string, 0, len(channels))
	seen := make(map[string]struct{}, len(channels))
	for _, raw := range channels {
		value := normalizeSettingTextWithRuneLimit(raw, affiliateWithdrawChannelMaxRune)
		if value == "" {
			continue
		}
		key := strings.ToLower(value)
		if _, ok := seen[key]; ok {
			continue
		}
		seen[key] = struct{}{}
		result = append(result, value)
		if len(result) >= affiliateWithdrawChannelsMaxSize {
			break
		}
	}
	return result
}
