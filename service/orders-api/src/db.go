package main

import (
	"context"
	"errors"
	"fmt"
	"net"
	"os"
	"strconv"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/feature/rds/auth"
	"github.com/aws/aws-sdk-go-v2/service/rds"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// newPool reads PGDATABASE/PGUSER/PGSSLMODE from the environment, and the
// endpoint from PGHOST/PGPORT or, failing that, by looking up DB_INSTANCE_ID
// (the RDS hostname only exists after apply, so GitOps manifests carry the
// instance id instead). There is no PGPASSWORD: tokens last 15 minutes, so one
// is minted per new connection.
func newPool(ctx context.Context, awsCfg aws.Config) (*pgxpool.Pool, error) {
	host, port := os.Getenv("PGHOST"), uint16(0)
	if id := os.Getenv("DB_INSTANCE_ID"); id != "" && host == "" {
		var err error
		if host, port, err = lookupEndpoint(ctx, rds.NewFromConfig(awsCfg), id); err != nil {
			return nil, err
		}
	}
	cfg, err := poolConfig(host, port)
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

// poolConfig parses the host into the config, rather than setting it
// afterwards, because pgx derives TLS (from PGSSLMODE) per parsed host: a
// host-less parse defaults to a Unix socket with TLS off.
func poolConfig(host string, port uint16) (*pgxpool.Config, error) {
	var conn string
	if host != "" {
		conn = "host=" + host
		if port != 0 {
			conn += " port=" + strconv.Itoa(int(port))
		}
	}
	return pgxpool.ParseConfig(conn)
}

type rdsDescriber interface {
	DescribeDBInstances(context.Context, *rds.DescribeDBInstancesInput, ...func(*rds.Options)) (*rds.DescribeDBInstancesOutput, error)
}

func lookupEndpoint(ctx context.Context, client rdsDescriber, id string) (string, uint16, error) {
	out, err := client.DescribeDBInstances(ctx, &rds.DescribeDBInstancesInput{DBInstanceIdentifier: aws.String(id)})
	if err != nil {
		return "", 0, fmt.Errorf("describe %s: %w", id, err)
	}
	if len(out.DBInstances) == 0 || out.DBInstances[0].Endpoint == nil || out.DBInstances[0].Endpoint.Address == nil {
		return "", 0, errors.New("db instance " + id + " has no endpoint yet")
	}
	ep := out.DBInstances[0].Endpoint
	return aws.ToString(ep.Address), uint16(aws.ToInt32(ep.Port)), nil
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
