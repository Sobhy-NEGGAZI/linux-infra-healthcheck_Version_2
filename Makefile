.PHONY: lint test check install uninstall
lint:
	shellcheck -x bin/healthcheck install.sh tests/run.sh lib/*.sh
	shellcheck -s bash modules/*.sh
test:
	./tests/run.sh
check: lint test
install:
	./install.sh
uninstall:
	./install.sh --uninstall
