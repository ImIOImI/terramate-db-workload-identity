package main

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

type fakeStore struct {
	orders  []Order
	pingErr error
}

func (f *fakeStore) Ping(context.Context) error { return f.pingErr }

func (f *fakeStore) CreateOrder(_ context.Context, item string, qty int) (Order, error) {
	o := Order{ID: int64(len(f.orders) + 1), Item: item, Quantity: qty, CreatedAt: time.Unix(0, 0).UTC()}
	f.orders = append(f.orders, o)
	return o, nil
}

func (f *fakeStore) ListOrders(context.Context) ([]Order, error) { return f.orders, nil }

func (f *fakeStore) CurrentUser(context.Context) (string, error) { return "orders_api", nil }

type fakeIdentity string

func (f fakeIdentity) CallerARN(context.Context) (string, error) { return string(f), nil }

func do(t *testing.T, mux http.Handler, method, path, body string) *httptest.ResponseRecorder {
	t.Helper()
	rec := httptest.NewRecorder()
	mux.ServeHTTP(rec, httptest.NewRequest(method, path, strings.NewReader(body)))
	return rec
}

func TestCreateThenList(t *testing.T) {
	mux := newMux(&fakeStore{}, fakeIdentity("arn"))

	rec := do(t, mux, "POST", "/orders", `{"item":" widget ","quantity":3}`)
	if rec.Code != http.StatusCreated {
		t.Fatalf("create: got %d %s", rec.Code, rec.Body)
	}

	rec = do(t, mux, "GET", "/orders", "")
	var got []Order
	if err := json.Unmarshal(rec.Body.Bytes(), &got); err != nil {
		t.Fatal(err)
	}
	if len(got) != 1 || got[0].Item != "widget" || got[0].Quantity != 3 {
		t.Fatalf("list: got %+v", got)
	}
}

func TestListEmptyIsArray(t *testing.T) {
	rec := do(t, newMux(&fakeStore{}, fakeIdentity("arn")), "GET", "/orders", "")
	if strings.TrimSpace(rec.Body.String()) != "[]" {
		t.Fatalf("got %q", rec.Body.String())
	}
}

func TestCreateRejectsBadInput(t *testing.T) {
	mux := newMux(&fakeStore{}, fakeIdentity("arn"))
	for _, body := range []string{`{"item":"","quantity":1}`, `{"item":"x","quantity":0}`, `not json`} {
		if rec := do(t, mux, "POST", "/orders", body); rec.Code != http.StatusBadRequest {
			t.Errorf("%s: got %d", body, rec.Code)
		}
	}
}

func TestHealthzReflectsDB(t *testing.T) {
	if rec := do(t, newMux(&fakeStore{pingErr: errors.New("down")}, fakeIdentity("arn")), "GET", "/healthz", ""); rec.Code != http.StatusServiceUnavailable {
		t.Fatalf("got %d", rec.Code)
	}
	if rec := do(t, newMux(&fakeStore{}, fakeIdentity("arn")), "GET", "/healthz", ""); rec.Code != http.StatusOK {
		t.Fatalf("got %d", rec.Code)
	}
}

func TestWhoami(t *testing.T) {
	rec := do(t, newMux(&fakeStore{}, fakeIdentity("arn:aws:sts::1:assumed-role/r/s")), "GET", "/whoami", "")
	var got map[string]string
	_ = json.Unmarshal(rec.Body.Bytes(), &got)
	if got["db_user"] != "orders_api" || got["aws_identity"] != "arn:aws:sts::1:assumed-role/r/s" {
		t.Fatalf("got %v", got)
	}
}
