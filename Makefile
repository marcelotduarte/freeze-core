# Makefile to automate some tools
SHELL=/bin/bash
PATH := $(shell python -c "import sysconfig; print(sysconfig.get_path('scripts'))"):$(PATH)

PY_PLATFORM := $(shell python -c "import sysconfig; print(sysconfig.get_platform())")
PRE_COMMIT_OPTIONS := --show-diff-on-failure --color=always --all-files --hook-stage=manual

COV_TMPDIR := $(shell mktemp -d)

.PHONY: all
all: install

.PHONY: prek
prek: install
	@(prek run $(PRE_COMMIT_OPTIONS) || true)
	@prek cache gc -q

.PHONY: clean
clean: uninstall
	@rm -rf build dist wheelhouse .coverage*
	@rm -f src/*/bases/*-cpython-3* src/*/legacy/*-cpython-3*
	@find . -type d -name "__pycache__" -exec rm -rf {} +
	@find . -type f -name "*.py[co]" -delete
	@prek cache clean -q

.PHONY: install
install:
	./ci/install-tools.sh --dev
	if ! [ -f .git/hooks/pre-commit ]; then\
		prek install --install-hooks --overwrite -t pre-commit;\
	fi

.PHONY: uninstall
uninstall:
	@prek uninstall -q
	@rm -f .git/hooks/pre-commit

.PHONY: update
update: install
	prek update --freeze
	$(MAKE) prek

.PHONY: wheel
wheel:
	./ci/build-wheel.sh --install

.PHONY: tests
tests:
	./ci/install-tools.sh --tests
	@rm -rf build dist wheelhouse
	./ci/build-wheel.sh --install
	cp pyproject.toml "$(COV_TMPDIR)"/
	cp -a tests/ "$(COV_TMPDIR)"/
	cp -a wheelhouse "$(COV_TMPDIR)"/
	cd "$(COV_TMPDIR)" && (pytest || pytest --last-failed --last-failed-no-failures none -s || true)

.PHONY: cov
cov:
	./ci/install-tools.sh --tests
	@rm -rf build dist wheelhouse
	./ci/build-wheel.sh --install
	cp pyproject.toml "$(COV_TMPDIR)"/
	cp -a tests/ "$(COV_TMPDIR)"/
	cp -a wheelhouse "$(COV_TMPDIR)"/
	cd "$(COV_TMPDIR)" && (coverage run || coverage run -m pytest --last-failed --last-failed-no-failures none -s || true)
	coverage combine --keep --quiet -a $(COV_TMPDIR)/
	coverage report
	coverage html --show-contexts
