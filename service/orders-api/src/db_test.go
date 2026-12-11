package main

import (
	"context"
	"testing"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/rds"
	"github.com/aws/aws-sdk-go-v2/service/rds/types"
)

type fakeRDS struct {
	gotID string
	out   *rds.DescribeDBInstancesOutput
}

func (f *fakeRDS) DescribeDBInstances(_ context.Context, in *rds.DescribeDBInstancesInput, _ ...func(*rds.Options)) (*rds.DescribeDBInstancesOutput, error) {
	f.gotID = aws.ToString(in.DBInstanceIdentifier)
	return f.out, nil
}

func TestLookupEndpoint(t *testing.T) {
	f := &fakeRDS{out: &rds.DescribeDBInstancesOutput{DBInstances: []types.DBInstance{{
		Endpoint: &types.Endpoint{Address: aws.String("db.example"), Port: aws.Int32(5432)},
	}}}}
	host, port, err := lookupEndpoint(context.Background(), f, "tmdb-dev-orders")
	if err != nil || host != "db.example" || port != 5432 || f.gotID != "tmdb-dev-orders" {
		t.Fatalf("got %q %d %v (asked for %q)", host, port, err, f.gotID)
	}
}

func TestLookupEndpointNotReady(t *testing.T) {
	f := &fakeRDS{out: &rds.DescribeDBInstancesOutput{DBInstances: []types.DBInstance{{}}}}
	if _, _, err := lookupEndpoint(context.Background(), f, "x"); err == nil {
		t.Fatal("want error for an instance without an endpoint")
	}
}

func TestPoolConfigUsesTLSForLookedUpHost(t *testing.T) {
	t.Setenv("PGHOST", "")
	t.Setenv("PGSSLMODE", "require")
	cfg, err := poolConfig("10.0.0.5", 5432)
	if err != nil {
		t.Fatal(err)
	}
	if cfg.ConnConfig.Host != "10.0.0.5" || cfg.ConnConfig.Port != 5432 {
		t.Fatalf("got %s:%d", cfg.ConnConfig.Host, cfg.ConnConfig.Port)
	}
	if cfg.ConnConfig.TLSConfig == nil {
		t.Fatal("sslmode=require but no TLS config: RDS IAM logins need TLS")
	}
	for _, fb := range cfg.ConnConfig.Fallbacks {
		if fb.TLSConfig == nil {
			t.Fatal("plaintext fallback with sslmode=require")
		}
	}
}
