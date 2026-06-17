package service

import (
	"testing"

	"github.com/dujiao-next/internal/constants"
)

func TestGetAffiliateSettingFallback(t *testing.T) {
	repo := newMockSettingRepo()
	svc := NewSettingService(repo)

	setting, err := svc.GetAffiliateSetting()
	if err != nil {
		t.Fatalf("get affiliate setting failed: %v", err)
	}
	if setting.Enabled {
		t.Fatalf("expected default enabled false")
	}
	if setting.CommissionRate != 30 {
		t.Fatalf("expected default commission rate 30, got %v", setting.CommissionRate)
	}
	if !setting.TieredEnabled {
		t.Fatalf("expected default tiered enabled true")
	}
	if len(setting.CommissionTiers) != 3 {
		t.Fatalf("expected 3 default tiers, got %d", len(setting.CommissionTiers))
	}
	// 默认阶梯: <1000→30%, ≥1000→35%, ≥5000→40%
	if setting.ResolveRate(500) != 30 {
		t.Fatalf("expected rate 30 at perf=500, got %v", setting.ResolveRate(500))
	}
	if setting.ResolveRate(1000) != 35 {
		t.Fatalf("expected rate 35 at perf=1000, got %v", setting.ResolveRate(1000))
	}
	if setting.ResolveRate(4999) != 35 {
		t.Fatalf("expected rate 35 at perf=4999, got %v", setting.ResolveRate(4999))
	}
	if setting.ResolveRate(5000) != 40 {
		t.Fatalf("expected rate 40 at perf=5000, got %v", setting.ResolveRate(5000))
	}
	if setting.ResolveRate(99999) != 40 {
		t.Fatalf("expected rate 40 at perf=99999, got %v", setting.ResolveRate(99999))
	}
	if setting.ConfirmDays != 0 {
		t.Fatalf("expected default confirm days 0, got %d", setting.ConfirmDays)
	}
	if setting.MinWithdrawAmount != 0 {
		t.Fatalf("expected default min withdraw amount 0, got %v", setting.MinWithdrawAmount)
	}
	if len(setting.WithdrawChannels) != 0 {
		t.Fatalf("expected default withdraw channels empty, got %v", setting.WithdrawChannels)
	}
}

func TestUpdateAffiliateSettingNormalize(t *testing.T) {
	repo := newMockSettingRepo()
	svc := NewSettingService(repo)

	setting, err := svc.UpdateAffiliateSetting(AffiliateSetting{
		Enabled:           true,
		CommissionRate:    123.456,
		ConfirmDays:       -10,
		MinWithdrawAmount: -100.239,
		WithdrawChannels:  []string{"  usdt  ", "USDT", "", "paypal"},
	})
	if err != nil {
		t.Fatalf("update affiliate setting failed: %v", err)
	}
	if !setting.Enabled {
		t.Fatalf("expected enabled true")
	}
	if setting.CommissionRate != 100 {
		t.Fatalf("expected commission rate clamp to 100, got %v", setting.CommissionRate)
	}
	if setting.ConfirmDays != 0 {
		t.Fatalf("expected confirm days clamp to 0, got %d", setting.ConfirmDays)
	}
	if setting.MinWithdrawAmount != 0 {
		t.Fatalf("expected min withdraw amount clamp to 0, got %v", setting.MinWithdrawAmount)
	}
	if len(setting.WithdrawChannels) != 2 {
		t.Fatalf("expected 2 withdraw channels, got %v", setting.WithdrawChannels)
	}
	if setting.WithdrawChannels[0] != "usdt" || setting.WithdrawChannels[1] != "paypal" {
		t.Fatalf("unexpected withdraw channels: %v", setting.WithdrawChannels)
	}

	saved, ok := repo.store[constants.SettingKeyAffiliateConfig]
	if !ok {
		t.Fatalf("expected affiliate setting saved")
	}
	if saved["commission_rate"] != 100.0 {
		t.Fatalf("expected saved commission rate 100, got %v", saved["commission_rate"])
	}
}

// TestAffiliateTieredResolveRate 验证阶梯档位解析(老板规则: <1000→30, ≥1000→35, ≥5000→40)
func TestAffiliateTieredResolveRate(t *testing.T) {
	setting := NormalizeAffiliateSetting(AffiliateSetting{
		Enabled:         true,
		TieredEnabled:   true,
		CommissionTiers: AffiliateDefaultTiers(),
	})
	cases := []struct {
		perf float64
		want float64
	}{
		{0, 30},
		{1, 30},
		{999.99, 30},
		{1000, 35},   // 达到即升档
		{1000.01, 35},
		{4999.99, 35},
		{5000, 40},   // 达到即升档
		{123456, 40},
	}
	for _, c := range cases {
		if got := setting.ResolveRate(c.perf); got != c.want {
			t.Fatalf("ResolveRate(%v) = %v, want %v", c.perf, got, c.want)
		}
	}
}

// TestAffiliateTieredDisabledFallback 阶梯关闭时回退固定比例
func TestAffiliateTieredDisabledFallback(t *testing.T) {
	setting := NormalizeAffiliateSetting(AffiliateSetting{
		Enabled:        true,
		TieredEnabled:  false,
		CommissionRate: 25,
	})
	for _, perf := range []float64{0, 1000, 5000, 99999} {
		if got := setting.ResolveRate(perf); got != 25 {
			t.Fatalf("disabled-tier ResolveRate(%v) = %v, want 25", perf, got)
		}
	}
}

// TestAffiliateTieredNormalizeSort 验证乱序输入会被排序+去重
func TestAffiliateTieredNormalizeSort(t *testing.T) {
	setting := NormalizeAffiliateSetting(AffiliateSetting{
		Enabled:       true,
		TieredEnabled: true,
		CommissionTiers: []AffiliateCommissionTier{
			{MinPerformance: 5000, RatePercent: 40},
			{MinPerformance: 0, RatePercent: 30},
			{MinPerformance: 1000, RatePercent: 35},
			{MinPerformance: 1000, RatePercent: 99}, // 重复门槛, 应被去重(保留先出现的35)
		},
	})
	if len(setting.CommissionTiers) != 3 {
		t.Fatalf("expected 3 tiers after dedup, got %d", len(setting.CommissionTiers))
	}
	if setting.CommissionTiers[0].MinPerformance != 0 ||
		setting.CommissionTiers[1].MinPerformance != 1000 ||
		setting.CommissionTiers[2].MinPerformance != 5000 {
		t.Fatalf("tiers not sorted ascending: %+v", setting.CommissionTiers)
	}
	if setting.ResolveRate(1000) != 35 {
		t.Fatalf("expected dedup keep first(35) at 1000, got %v", setting.ResolveRate(1000))
	}
}

// TestAffiliateTieredValidation 校验: 启用阶梯但缺少0门槛起始档应报错
func TestAffiliateTieredValidation(t *testing.T) {
	err := ValidateAffiliateSetting(AffiliateSetting{
		Enabled:       true,
		TieredEnabled: true,
		CommissionTiers: []AffiliateCommissionTier{
			{MinPerformance: 1000, RatePercent: 35},
		},
	})
	if err == nil {
		t.Fatalf("expected error when tier missing zero-base start")
	}
}

// TestAffiliateTierMapRoundTrip 防回归: 存储归一化(经 []map[string]interface{})不应丢失阶梯
// 复现并锁定 normalizeAffiliateSettingMap → parseAffiliateTiers 的类型断言 bug
func TestAffiliateTierMapRoundTrip(t *testing.T) {
	original := NormalizeAffiliateSetting(AffiliateSetting{
		Enabled:         true,
		TieredEnabled:   true,
		CommissionTiers: AffiliateDefaultTiers(),
	})
	// 模拟 Update 存储链路: ToMap → normalizeAffiliateSettingMap → fromJSON
	stored := AffiliateSettingToMap(original)
	normalized := normalizeAffiliateSettingMap(stored)

	tiers := parseAffiliateTiers(normalized["commission_tiers"])
	if len(tiers) != 3 {
		t.Fatalf("round-trip lost tiers: expected 3, got %d", len(tiers))
	}
	if tiers[0].RatePercent != 30 || tiers[1].RatePercent != 35 || tiers[2].RatePercent != 40 {
		t.Fatalf("round-trip tier rates wrong: %+v", tiers)
	}
}
