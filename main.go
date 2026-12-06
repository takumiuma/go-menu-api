package main

import (
	"go-menu/router"
	"log"
	"os"
)

func main() {
	s := router.NewServer()
	// Cloud Run などは PORT 環境変数で待ち受けポートを指定する（未指定なら 8080）
	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}
	if err := s.Run(":" + port); err != nil {
		log.Fatal("サーバーの起動に失敗しました: ", err)
	}
}
