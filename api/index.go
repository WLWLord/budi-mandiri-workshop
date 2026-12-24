// Vercel function entrypoint. All domain modules share this one Go application.
package handler

import (
	"net/http"

	"bm-workshop/pkg/webapp"
)

func Handler(w http.ResponseWriter, r *http.Request) {
	webapp.Handler(w, r)
}
