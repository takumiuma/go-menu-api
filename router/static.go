package router

import (
	"net/http"
	"os"
	"path"
	"path/filepath"
	"strings"

	"github.com/gin-gonic/gin"
)

// registerStatic はフロントエンド（Nuxt の generate 出力）を同一オリジンで配信する。
// staticDir が空なら何もしない（API 単体で動かす従来の構成）。
//
// - /v1 配下は API 用のため、未定義パスは JSON の 404 を返す
// - 実在するファイル（/favorites/index.html のようなディレクトリ index を含む）はそのまま返す
// - それ以外は SPA のフォールバックとして index.html を返す
func registerStatic(r *gin.Engine, staticDir string) {
	if staticDir == "" {
		return
	}

	indexFile := filepath.Join(staticDir, "index.html")
	fileServer := http.FileServer(http.Dir(staticDir))

	r.NoRoute(func(c *gin.Context) {
		reqPath := c.Request.URL.Path

		if reqPath == "/v1" || strings.HasPrefix(reqPath, "/v1/") {
			c.JSON(http.StatusNotFound, gin.H{"message": "not found"})
			return
		}

		if c.Request.Method != http.MethodGet && c.Request.Method != http.MethodHead {
			c.JSON(http.StatusNotFound, gin.H{"message": "not found"})
			return
		}

		if staticFileExists(staticDir, reqPath) {
			// http.FileServer がパストラバーサル対策とディレクトリの index.html 解決を行う
			fileServer.ServeHTTP(c.Writer, c.Request)
			return
		}

		c.File(indexFile)
	})
}

// staticFileExists は reqPath に対応するファイル（またはディレクトリ内の index.html）が
// staticDir 配下に存在するかを判定する。
func staticFileExists(staticDir, reqPath string) bool {
	// path.Clean に先頭 "/" 付きで渡すことで ".." が staticDir の外に出ないようにする
	cleaned := path.Clean("/" + reqPath)
	full := filepath.Join(staticDir, filepath.FromSlash(cleaned))

	info, err := os.Stat(full)
	if err != nil {
		return false
	}
	if info.IsDir() {
		_, err := os.Stat(filepath.Join(full, "index.html"))
		return err == nil
	}
	return true
}
