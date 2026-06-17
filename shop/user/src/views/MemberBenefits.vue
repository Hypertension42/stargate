<template>
  <div class="member-benefits-page min-h-screen theme-page pt-20 pb-16">
    <div class="container mx-auto px-4 max-w-5xl">
      <!-- 标题 -->
      <div class="text-center mb-12 mt-8">
        <h1 class="text-4xl md:text-6xl font-black mb-4 tracking-tight theme-text-primary">
          会员特权
        </h1>
        <p class="theme-text-secondary text-lg max-w-2xl mx-auto">
          累计充值越多，等级越高，享受越多折扣优惠
        </p>
      </div>

      <!-- 加载中 -->
      <div v-if="loading" class="text-center py-20 theme-text-secondary">
        <div class="inline-block w-8 h-8 border-2 border-current border-t-transparent rounded-full animate-spin"></div>
        <p class="mt-4">加载中…</p>
      </div>

      <!-- 等级卡片 -->
      <div v-else-if="levels.length > 0" class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-6">
        <div
          v-for="level in levels"
          :key="level.id"
          class="theme-panel backdrop-blur-xl border theme-border rounded-3xl p-6 shadow-2xl flex flex-col items-center text-center transition-transform hover:-translate-y-1"
          :class="level.discount_rate < 100 ? 'ring-1 theme-border' : ''"
        >
          <div class="text-5xl mb-3">{{ level.icon || '🎖️' }}</div>
          <h2 class="text-xl font-bold theme-text-primary mb-2">{{ levelName(level) }}</h2>

          <!-- 折扣 -->
          <div class="mb-4">
            <template v-if="level.discount_rate < 100">
              <span class="text-3xl font-black theme-text-accent">{{ (level.discount_rate / 10).toFixed(1) }}</span>
              <span class="theme-text-secondary"> 折</span>
            </template>
            <template v-else>
              <span class="text-lg font-bold theme-text-secondary">原价</span>
            </template>
          </div>

          <!-- 门槛 -->
          <div class="mt-auto w-full pt-4 border-t theme-border">
            <p class="text-xs theme-text-muted">升级门槛</p>
            <p class="text-sm font-medium theme-text-primary mt-1">
              <template v-if="level.recharge_threshold > 0">
                累计充值 ¥{{ fmt(level.recharge_threshold) }}
              </template>
              <template v-else>
                注册即享
              </template>
            </p>
          </div>
        </div>
      </div>

      <!-- 空态 -->
      <div v-else class="text-center py-20 theme-text-secondary">
        暂未配置会员等级
      </div>

      <!-- 说明 -->
      <div v-if="levels.length > 0" class="mt-12 theme-panel border theme-border rounded-2xl p-6 theme-text-secondary text-sm leading-relaxed">
        <h3 class="font-bold theme-text-primary mb-2">规则说明</h3>
        <ul class="list-disc list-inside space-y-1">
          <li>会员等级根据累计充值金额自动升级，无需手动申请。</li>
          <li>折扣在下单时自动应用于支持会员价的商品。</li>
          <li>等级一经达成长期有效。</li>
        </ul>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, onMounted } from 'vue'
import { memberLevelAPI } from '../api'
import type { PublicMemberLevel } from '../api/types'

const levels = ref<PublicMemberLevel[]>([])
const loading = ref(false)

const fmt = (n: number) => (n || 0).toFixed(0)

const levelName = (level: PublicMemberLevel) => {
  if (level.name && typeof level.name === 'object') {
    return level.name['zh-CN'] || level.name['en'] || level.slug
  }
  return level.slug
}

const load = async () => {
  loading.value = true
  try {
    const response = await memberLevelAPI.list()
    const data = (response.data.data || []) as PublicMemberLevel[]
    // 按 sort_order 升序展示
    levels.value = data.slice().sort((a, b) => (a.sort_order || 0) - (b.sort_order || 0))
  } catch (e) {
    console.error('加载会员等级失败', e)
    levels.value = []
  } finally {
    loading.value = false
  }
}

onMounted(load)
</script>
