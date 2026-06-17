package public

import (
	"time"

	shared "github.com/dujiao-next/internal/http/handlers/shared"
	"github.com/dujiao-next/internal/http/response"
	"github.com/gin-gonic/gin"
)

// GetDailyLeaderboard 获取每日封神榜(公开)
// 查询参数 date=YYYY-MM-DD(可选, 默认今天)
func (h *Handler) GetDailyLeaderboard(c *gin.Context) {
	day := time.Now()
	if raw := c.Query("date"); raw != "" {
		if parsed, err := time.ParseInLocation("2006-01-02", raw, time.Local); err == nil {
			day = parsed
		}
	}

	board, err := h.LeaderboardService.GetDailyLeaderboard(day)
	if err != nil {
		shared.RespondError(c, response.CodeInternal, "error.leaderboard_fetch_failed", err)
		return
	}
	response.Success(c, board)
}
