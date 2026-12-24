// Package webapp is the public adapter used by hosted entrypoints.
package webapp

import (
	"net/http"

	"bm-workshop/internal/app"
)

func Handler(w http.ResponseWriter, r *http.Request) {
	a, err := app.Default()
	if err != nil {
		http.Error(w, "Database configuration unavailable", http.StatusServiceUnavailable)
		return
	}
	a.ServeHTTP(w, r)
}
