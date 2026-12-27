GO ?= go
GOLANGCI_LINT ?= golangci-lint

# Build against the versions in go.mod, not a surrounding go.work.
export GOWORK := off

.DEFAULT_GOAL := check

.PHONY: deps-update tidy tidy-check fmt build test lint buf-check check verify breaking generate

# GOPRIVATE skips the module proxy, which lags behind freshly pushed tags.
deps-update: export GOPRIVATE := github.com/go-sphere/*
deps-update:
	$(GO) mod tidy
	$(GO) list -m -f '{{if not (or .Main .Indirect .Replace)}}{{.Path}}{{end}}' all | xargs -r $(GO) get -u
	$(GO) mod tidy

tidy:
	$(GO) mod tidy

# Changes nothing: fails if go.mod or go.sum is not tidy.
tidy-check:
	$(GO) mod tidy -diff

fmt:
	$(GOLANGCI_LINT) fmt --no-config --enable gofmt --enable goimports
	buf format -w

build:
	$(GO) build ./...

test:
	$(GO) test ./...

lint: buf-check
	$(GOLANGCI_LINT) fmt --no-config --enable gofmt --enable goimports --diff
	$(GO) vet ./...
	$(GOLANGCI_LINT) run --no-config

# The proto module is the published artifact: lint it for style and compile it
# so a bad import or descriptor never reaches buf.build.
buf-check:
	buf lint
	buf build

check: tidy-check lint test

verify: check breaking

LATEST_TAG = $(shell git describe --tags --abbrev=0 2>/dev/null)

breaking:
	@test -n "$(LATEST_TAG)" || { echo "error: no git tags to compare with (fetch them, e.g. fetch-depth: 0)" >&2; exit 1; }
	buf breaking . --against ".git#tag=$(LATEST_TAG)"

generate:
	buf generate
	buf format -w
	buf lint
	buf push
