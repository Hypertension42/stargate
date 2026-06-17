<template>
  <div class="leaderboard-page min-h-screen theme-page pt-20 pb-16">
    <div class="container mx-auto px-4 max-w-5xl">
      <!-- 标题 -->
      <div class="text-center mb-10 mt-8">
        <h1 class="text-4xl md:text-6xl font-black mb-4 tracking-tight theme-text-primary">
          🏆 封神榜
        </h1>
        <p class="theme-text-secondary text-lg">{{ board?.date || '' }} · 每日英雄榜</p>
      </div>

      <!-- 加载中 -->
      <div v-if="loading" class="text-center py-20 theme-text-secondary">
        <div class="inline-block w-8 h-8 border-2 border-current border-t-transparent rounded-full animate-spin"></div>
        <p class="mt-4">榜单加载中…</p>
      </div>

      <!-- 榜单卡片 -->
      <div v-else class="grid grid-cols-1 md:grid-cols-2 gap-6">
        <!-- 销售额榜 -->
        <div class="theme-panel backdrop-blur-xl border theme-border rounded-3xl p-8 shadow-2xl">
          <div class="flex items-center gap-3 mb-4">
            <span class="text-3xl">💰</span>
            <h2 class="text-xl font-bold theme-text-primary">销售额王</h2>
          </div>
          <template v-if="board?.top_sales">
            <div class="text-3xl font-black theme-text-accent mb-1">{{ board.top_sales.display_name }}</div>
            <div class="theme-text-secondary">今日销售额 <span class="font-bold theme-text-primary">¥{{ fmt(board.top_sales.amount) }}</span></div>
          </template>
          <div v-else class="theme-text-secondary py-4">今日暂无数据，虚位以待 👑</div>
        </div>

        <!-- 出单数量榜 -->
        <div class="theme-panel backdrop-blur-xl border theme-border rounded-3xl p-8 shadow-2xl">
          <div class="flex items-center gap-3 mb-4">
            <span class="text-3xl">📦</span>
            <h2 class="text-xl font-bold theme-text-primary">出单王</h2>
          </div>
          <template v-if="board?.top_order_count">
            <div class="text-3xl font-black theme-text-accent mb-1">{{ board.top_order_count.display_name }}</div>
            <div class="theme-text-secondary">今日出单 <span class="font-bold theme-text-primary">{{ board.top_order_count.count }}</span> 单</div>
          </template>
          <div v-else class="theme-text-secondary py-4">今日暂无数据，虚位以待 👑</div>
        </div>

        <!-- 单笔金额榜 -->
        <div class="theme-panel backdrop-blur-xl border theme-border rounded-3xl p-8 shadow-2xl">
          <div class="flex items-center gap-3 mb-4">
            <span class="text-3xl">💎</span>
            <h2 class="text-xl font-bold theme-text-primary">豪气王（单笔最大）</h2>
          </div>
          <template v-if="board?.top_single_amount">
            <div class="text-3xl font-black theme-text-accent mb-1">{{ board.top_single_amount.display_name }}</div>
            <div class="theme-text-secondary">单笔最高 <span class="font-bold theme-text-primary">¥{{ fmt(board.top_single_amount.amount) }}</span></div>
          </template>
          <div v-else class="theme-text-secondary py-4">今日暂无数据，虚位以待 👑</div>
        </div>

        <!-- 首单榜 -->
        <div class="theme-panel backdrop-blur-xl border theme-border rounded-3xl p-8 shadow-2xl">
          <div class="flex items-center gap-3 mb-4">
            <span class="text-3xl">⏰</span>
            <h2 class="text-xl font-bold theme-text-primary">头啖汤（今日首单）</h2>
          </div>
          <template v-if="board?.first_order">
            <div class="text-3xl font-black theme-text-accent mb-1">{{ board.first_order.display_name }}</div>
            <div class="theme-text-secondary">{{ board.first_order.paid_at || '' }} 抢得头单 🎉</div>
          </template>
          <div v-else class="theme-text-secondary py-4">今日暂无数据，虚位以待 👑</div>
        </div>
      </div>

      <!-- 刷新按钮 -->
      <div class="text-center mt-10">
        <button
          @click="load"
          :disabled="loading"
          class="px-6 py-2 rounded-xl border theme-border theme-surface-soft theme-text-primary hover:opacity-80 transition disabled:opacity-50">
          刷新榜单
        </button>
      </div>
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, onMounted } from 'vue'
import { leaderboardAPI, type DailyLeaderboard } from '../api/leaderboard'

const board = ref<DailyLeaderboard | null>(null)
const loading = ref(false)

const fmt = (n: number) => (n || 0).toFixed(2)

const load = async () => {
  loading.value = true
  try {
    const response = await leaderboardAPI.daily()
    board.value = response.data.data || null
  } catch (e) {
    console.error('加载封神榜失败', e)
    board.value = null
  } finally {
    loading.value = false
  }
}

onMounted(load)
</script>
