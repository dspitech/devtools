test:
	./tests/run_tests.sh

lint:
	shellcheck -S warning -s bash bin/devtools lib/*.sh build-deb.sh tests/*.sh scripts/*.sh

deb:
	./build-deb.sh
