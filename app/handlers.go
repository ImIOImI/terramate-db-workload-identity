package main

import (
	"context"
	"encoding/json"
	"log"
	"net/http"
	"strings"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/sts"
)

type Order struct {
	ID        int64     `json:"id"`
	Item      string    `json:"item"`
	Quantity  int       `json:"quantity"`
	CreatedAt time.Time `json:"created_at"`
}

type Store interface {
	Ping(ctx context.Context) error
	CreateOrder(ctx context.Context, item string, quantity int) (Order, error)
	ListOrders(ctx context.Context) ([]Order, error)
	CurrentUser(ctx context.Context) (string, error)
}

type Identity interface {
	CallerARN(ctx context.Context) (string, error)
}

type stsIdentity struct{ client *sts.Client }

func (s stsIdentity) CallerARN(ctx context.Context) (string, error) {
	out, err := s.client.GetCallerIdentity(ctx, &sts.GetCallerIdentityInput{})
	if err != nil {
		return "", err
	}
	return aws.ToString(out.Arn), nil
}

func newMux(store Store, id Identity) *http.ServeMux {
	mux := http.NewServeMux()

	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) {
		if err := store.Ping(r.Context()); err != nil {
			httpError(w, http.StatusServiceUnavailable, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
	})

	mux.HandleFunc("GET /whoami", func(w http.ResponseWriter, r *http.Request) {
		dbUser, err := store.CurrentUser(r.Context())
		if err != nil {
			httpError(w, http.StatusServiceUnavailable, err)
			return
		}
		arn, err := id.CallerARN(r.Context())
		if err != nil {
			httpError(w, http.StatusBadGateway, err)
			return
		}
		writeJSON(w, http.StatusOK, map[string]string{"db_user": dbUser, "aws_identity": arn})
	})

	mux.HandleFunc("GET /orders", func(w http.ResponseWriter, r *http.Request) {
		orders, err := store.ListOrders(r.Context())
		if err != nil {
			httpError(w, http.StatusServiceUnavailable, err)
			return
		}
		if orders == nil {
			orders = []Order{}
		}
		writeJSON(w, http.StatusOK, orders)
	})

	mux.HandleFunc("POST /orders", func(w http.ResponseWriter, r *http.Request) {
		var in struct {
			Item     string `json:"item"`
			Quantity int    `json:"quantity"`
		}
		if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1<<16)).Decode(&in); err != nil {
			httpError(w, http.StatusBadRequest, err)
			return
		}
		in.Item = strings.TrimSpace(in.Item)
		if in.Item == "" || in.Quantity < 1 {
			writeJSON(w, http.StatusBadRequest, map[string]string{"error": "item is required and quantity must be >= 1"})
			return
		}
		o, err := store.CreateOrder(r.Context(), in.Item, in.Quantity)
		if err != nil {
			httpError(w, http.StatusServiceUnavailable, err)
			return
		}
		writeJSON(w, http.StatusCreated, o)
	})

	return mux
}

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func httpError(w http.ResponseWriter, status int, err error) {
	log.Printf("%d: %v", status, err)
	writeJSON(w, status, map[string]string{"error": err.Error()})
}
