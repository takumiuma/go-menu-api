package resource

import (
	"fmt"
	"log"
	"os"
	"sync"

	"go-menu/resource/menu"
	"go-menu/resource/user"

	"gorm.io/driver/postgres"
	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

// buildDSN は PostgreSQL 接続用の DSN を組み立てる。
// DATABASE_URL（Neon などが発行する接続文字列）があればそれを優先し、
// なければ DATASOURCE_* の個別の環境変数から組み立てる。
func buildDSN() string {
	if url := os.Getenv("DATABASE_URL"); url != "" {
		return url
	}

	sslMode := os.Getenv("DATASOURCE_SSLMODE")
	if sslMode == "" {
		// Neon などのマネージド Postgres は TLS 必須のため require を既定値にする。
		// ローカルの Postgres に繋ぐ場合は DATASOURCE_SSLMODE=disable を指定する。
		sslMode = "require"
	}

	return fmt.Sprintf("host=%s user=%s password=%s dbname=%s port=%s sslmode=%s TimeZone=Asia/Tokyo",
		os.Getenv("DATASOURCE_HOST"),
		os.Getenv("DATASOURCE_USERNAME"),
		os.Getenv("DATASOURCE_PASSWORD"),
		os.Getenv("DATASOURCE_NAME"),
		os.Getenv("DATASOURCE_PORT"),
		sslMode,
	)
}

var (
	dbOnce     sync.Once
	dbInstance *gorm.DB
)

// ConnectToDatabase はプロセス内で共有する DB 接続を返す。
// DI から複数回呼ばれても接続プールとマイグレーションは 1 回だけ作成・実行する。
func ConnectToDatabase() *gorm.DB {
	dbOnce.Do(func() {
		dbInstance = connect()
	})
	return dbInstance
}

func connect() *gorm.DB {
	// GORMを使ってデータベースに接続
	db, err := gorm.Open(postgres.Open(buildDSN()), &gorm.Config{
		// true:テーブル作成時に外部キー参照制約を無効化にすることで、マイグレーションエラーを防止
		DisableForeignKeyConstraintWhenMigrating: false,
	})
	if err != nil {
		log.Fatal("データベース接続に失敗しました: ", err)
	}

	// AutoMigrate実行
	// 新規の Postgres でもそのまま動くよう、メニュー関連テーブル（中間テーブル含む）も作成する
	err = db.AutoMigrate(
		&menu.Genre{},
		&menu.Category{},
		&menu.Menu{},
		&user.User{},
		&user.Favorite{},
	)
	if err != nil {
		log.Fatal("マイグレーションに失敗しました: ", err)
	}

	if err := seedMasterData(db); err != nil {
		log.Fatal("マスターデータの投入に失敗しました: ", err)
	}

	log.Println("データベース接続に成功しました")
	return db
}

// seedMasterData はジャンル・カテゴリのマスターデータを投入する。
// 既に存在する ID はスキップするため、起動のたびに実行しても安全。
func seedMasterData(db *gorm.DB) error {
	genres := []menu.Genre{
		{GenreId: 1, GenreName: "和食"},
		{GenreId: 2, GenreName: "中華料理"},
		{GenreId: 3, GenreName: "洋食"},
		{GenreId: 4, GenreName: "韓国料理"},
		{GenreId: 5, GenreName: "ファーストフード"},
		{GenreId: 6, GenreName: "その他"},
	}
	categories := []menu.Category{
		{CategoryId: 1, CategoryName: "肉"},
		{CategoryId: 2, CategoryName: "魚"},
		{CategoryId: 3, CategoryName: "野菜"},
		{CategoryId: 4, CategoryName: "ご飯もの"},
		{CategoryId: 5, CategoryName: "麺類"},
		{CategoryId: 6, CategoryName: "パン"},
		{CategoryId: 7, CategoryName: "スープ・汁物"},
		{CategoryId: 8, CategoryName: "その他"},
	}

	if err := db.Clauses(clause.OnConflict{DoNothing: true}).Create(&genres).Error; err != nil {
		return err
	}
	return db.Clauses(clause.OnConflict{DoNothing: true}).Create(&categories).Error
}
