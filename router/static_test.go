package router

import (
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"

	"github.com/gin-gonic/gin"
	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"
)

func setupStaticDir(t *testing.T) string {
	t.Helper()
	dir := t.TempDir()
	require.NoError(t, os.WriteFile(filepath.Join(dir, "index.html"), []byte("root-index"), 0o644))
	require.NoError(t, os.MkdirAll(filepath.Join(dir, "favorites"), 0o755))
	require.NoError(t, os.WriteFile(filepath.Join(dir, "favorites", "index.html"), []byte("favorites-index"), 0o644))
	require.NoError(t, os.MkdirAll(filepath.Join(dir, "_nuxt"), 0o755))
	require.NoError(t, os.WriteFile(filepath.Join(dir, "_nuxt", "app.js"), []byte("console.log(1)"), 0o644))
	return dir
}

func newStaticEngine(t *testing.T) *gin.Engine {
	t.Helper()
	gin.SetMode(gin.TestMode)
	r := gin.New()
	r.GET("/v1/ping", func(c *gin.Context) { c.JSON(http.StatusOK, gin.H{"message": "pong"}) })
	registerStatic(r, setupStaticDir(t))
	return r
}

func doRequest(r *gin.Engine, method, target string) *httptest.ResponseRecorder {
	w := httptest.NewRecorder()
	req := httptest.NewRequest(method, target, nil)
	r.ServeHTTP(w, req)
	return w
}

func TestRegisterStatic(t *testing.T) {
	r := newStaticEngine(t)

	t.Run("APIは従来どおり動く", func(t *testing.T) {
		w := doRequest(r, http.MethodGet, "/v1/ping")
		assert.Equal(t, http.StatusOK, w.Code)
		assert.Contains(t, w.Body.String(), "pong")
	})

	t.Run("未定義のAPIパスはJSONの404", func(t *testing.T) {
		w := doRequest(r, http.MethodGet, "/v1/unknown")
		assert.Equal(t, http.StatusNotFound, w.Code)
		assert.Contains(t, w.Body.String(), "not found")
	})

	t.Run("ルートはindex.htmlを返す", func(t *testing.T) {
		w := doRequest(r, http.MethodGet, "/")
		assert.Equal(t, http.StatusOK, w.Code)
		assert.Equal(t, "root-index", w.Body.String())
	})

	t.Run("静的アセットを返す", func(t *testing.T) {
		w := doRequest(r, http.MethodGet, "/_nuxt/app.js")
		assert.Equal(t, http.StatusOK, w.Code)
		assert.Equal(t, "console.log(1)", w.Body.String())
	})

	t.Run("プリレンダー済みページのディレクトリindexを返す", func(t *testing.T) {
		w := doRequest(r, http.MethodGet, "/favorites/")
		assert.Equal(t, http.StatusOK, w.Code)
		assert.Equal(t, "favorites-index", w.Body.String())
	})

	t.Run("存在しないパスはSPAフォールバックでindex.html", func(t *testing.T) {
		w := doRequest(r, http.MethodGet, "/some/client/route")
		assert.Equal(t, http.StatusOK, w.Code)
		assert.Equal(t, "root-index", w.Body.String())
	})

	t.Run("パストラバーサルで外部のファイルは読めない", func(t *testing.T) {
		w := doRequest(r, http.MethodGet, "/../../etc/passwd")
		assert.NotContains(t, w.Body.String(), "root:")
	})

	t.Run("GET以外の未定義パスは404", func(t *testing.T) {
		w := doRequest(r, http.MethodPost, "/some/page")
		assert.Equal(t, http.StatusNotFound, w.Code)
	})
}

func TestRegisterStaticDisabled(t *testing.T) {
	gin.SetMode(gin.TestMode)
	r := gin.New()
	registerStatic(r, "")

	w := doRequest(r, http.MethodGet, "/")
	assert.Equal(t, http.StatusNotFound, w.Code)
}

func TestAllowOrigins(t *testing.T) {
	t.Setenv("CORS_ALLOW_ORIGINS", "")
	assert.Equal(t, []string{"*"}, allowOrigins())

	t.Setenv("CORS_ALLOW_ORIGINS", "https://a.example.com, https://b.example.com,")
	assert.Equal(t, []string{"https://a.example.com", "https://b.example.com"}, allowOrigins())
}
