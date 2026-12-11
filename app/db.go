package main

import (
	"context"
	"fmt"
	"net"
	"strconv"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/feature/rds/auth"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// newPool reads PGHOST/PGPORT/PGDATABASE/PGUSER/PGSSLMODE from the
// environment. There is no PGPASSWORD: tokens last 15 minutes, so one is minted
// per new connection rather than once at startup.
func newPool(ctx context.Context, awsCfg aws.Config) (*pgxpool.Pool, error) {
	cfg, err := pgxpool.ParseConfig("")
	if err != nil {
		return nil, err
	}
	cfg.BeforeConnect = func(ctx context.Context, cc *pgx.ConnConfig) error {
		endpoint := net.JoinHostPort(cc.Host, strconv.Itoa(int(cc.Port)))
		token, err := auth.BuildAuthToken(ctx, endpoint, awsCfg.Region, cc.User, awsCfg.Credentials)
		if err != nil {
			return fmt.Errorf("rds auth token: %w", err)
		}
		cc.Password = token
		return nil
	}
	return pgxpool.NewWithConfig(ctx, cfg)
}

type pgStore struct {
	pool *pgxpool.Pool
}

func (s *pgStore) Migrate(ctx context.Context) error {
	_, err := s.pool.Exec(ctx, `CREATE TABLE IF NOT EXISTS orders (
		id         bigserial PRIMARY KEY,
		item       text        NOT NULL,
		quantity   int         NOT NULL CHECK (quantity > 0),
		created_at timestamptz NOT NULL DEFAULT now()
	)`)
	return err
}

func (s *pgStore) Ping(ctx context.Context) error {
	return s.pool.Ping(ctx)
}

func (s *pgStore) CreateOrder(ctx context.Context, item string, quantity int) (Order, error) {
	o := Order{Item: item, Quantity: quantity}
	err := s.pool.QueryRow(ctx,
		`INSERT INTO orders (item, quantity) VALUES ($1, $2) RETURNING id, created_at`,
		item, quantity,
	).Scan(&o.ID, &o.CreatedAt)
	return o, err
}

func (s *pgStore) ListOrders(ctx context.Context) ([]Order, error) {
	rows, err := s.pool.Query(ctx, `SELECT id, item, quantity, created_at FROM orders ORDER BY id`)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowToStructByPos[Order])
}

func (s *pgStore) CurrentUser(ctx context.Context) (string, error) {
	var u string
	err := s.pool.QueryRow(ctx, `SELECT current_user`).Scan(&u)
	return u, err
}
