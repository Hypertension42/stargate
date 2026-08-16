import { api, type ApiResponse } from './client'

export interface LeaderboardEntry {
    user_id: number
    display_name: string
    amount: number
    count: number
    order_no?: string
    paid_at?: string
}

export interface DailyLeaderboard {
    date: string
    top_sales: LeaderboardEntry | null
    top_order_count: LeaderboardEntry | null
    top_single_amount: LeaderboardEntry | null
    first_order: LeaderboardEntry | null
}

export const leaderboardAPI = {
    daily: (date?: string) =>
        api.get('/public/leaderboard', { params: date ? { date } : undefined }) as Promise<{ data: ApiResponse<DailyLeaderboard> }>,
}
