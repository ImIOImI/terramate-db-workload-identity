// orders-api: a tiny HTTP service whose only database credential is its IAM
// identity. Every new pooled connection gets a fresh RDS IAM auth token.
package main

import (
	"context"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/sts"
	"github.com/jackc/pgx/v5/pgxpool"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	awsCfg, err := config.LoadDefaultConfig(ctx)
	if err != nil {
		log.Fatalf("aws config: %v", err)
	}

	var pool *pgxpool.Pool
	if err := retry(ctx, 2*time.Minute, func(ctx context.Context) error {
		pool, err = newPool(ctx, awsCfg)
		return err
	}); err != nil {
		log.Fatalf("db pool: %v", err)
	}
	defer pool.Close()

	store := &pgStore{pool: pool}
	if err := retry(ctx, 2*time.Minute, store.Migrate); err != nil {
		log.Fatalf("migrate: %v", err)
	}

	srv := &http.Server{
		Addr:              envOr("LISTEN_ADDR", ":8080"),
		Handler:           newMux(store, stsIdentity{sts.NewFromConfig(awsCfg)}),
		ReadHeaderTimeout: 5 * time.Second,
	}
	go func() {
		<-ctx.Done()
		shutdown, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		_ = srv.Shutdown(shutdown)
	}()

	log.Printf("orders-api listening on %s", srv.Addr)
	if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		log.Fatal(err)
	}
}

// retry covers IAM propagation: a fresh role or policy can take seconds to be
// honoured, and the db user may still be being created.
func retry(ctx context.Context, budget time.Duration, fn func(context.Context) error) error {
	deadline := time.Now().Add(budget)
	for wait := time.Second; ; wait = min(wait*2, 15*time.Second) {
		err := fn(ctx)
		if err == nil || time.Now().After(deadline) {
			return err
		}
		log.Printf("retrying in %s: %v", wait, err)
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(wait):
		}
	}
}

func envOr(key, def string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return def
}
