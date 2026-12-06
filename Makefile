SECRETS_JSON=secrets/secrets.json
LOCKED_TAR=secrets/locked.tar.gpg
SECRETS_DIRECTORY=/etc/nixos/secrets
SECRETS_SPEC_FILE=./secrets/unlocked/spec.txt

# unlocking
unlock-json:
	gpg --output ${SECRETS_JSON} --decrypt ${SECRETS_JSON}.gpg

unlock-files:
	gpg --decrypt ${LOCKED_TAR} | tar -xf - -C ./secrets/unlocked

unlock: unlock-json unlock-files

setup-dummy-secrets:
	cp secrets/secrets.dummy.json $(SECRETS_JSON)

# lock
lock-json:
	gpg --symmetric ${SECRETS_JSON}

lock-files:
	cd ./secrets/unlocked && \
	tar \
		--exclude .gitkeep \
		--exclude .gitignore \
		--exclude spec.txt \
		-cvf \
		- \
		* \
	| gpg --symmetric -o ../locked.tar.gpg

lock: lock-json lock-files

install-secrets:
	@cat $(SECRETS_SPEC_FILE) \
	| grep -E "^($(shell hostname)|\\*)" \
	| while IFS=: read host filename perm owner group; do \
		install -m $$perm -o $$owner -g $$group ./secrets/unlocked/$$filename $(SECRETS_DIRECTORY)/$$filename; \
	done

fmt:
	nixfmt $(shell find . -name '*.nix')

check:
	nix flake check 'path:.' --all-systems
	# Fully instantiate every configuration so evaluation warnings (renamed
	# options, etc.) surface; `nix flake check` only forces toplevel to WHNF.
	nix eval 'path:.#nixosConfigurations' --json --apply 'cs: builtins.mapAttrs (_: c: c.config.system.build.toplevel.drvPath) cs' > /dev/null
	# Home configs are macOS-only; the agent-skills input uses IFD that only
	# builds on darwin, so skip this pass elsewhere (e.g. Linux CI).
	if [ "$$(uname)" = "Darwin" ]; then \
		nix eval 'path:.#homeConfigurations' --json --apply 'cs: builtins.mapAttrs (_: c: c.activationPackage.drvPath) cs' > /dev/null; \
	fi

dns\:plan:
	nix run .#dns-preview --

dns\:apply:
	nix run .#dns-apply -- --confirm

switch:
	@sudo nixos-rebuild switch --flake "path:.#$(shell hostname)"

apply\:home:
	nix run "path:.#homeConfigurations.\"$$(whoami)@$$(hostname)\".activationPackage"

apply\:home\:%:
	nix run "path:.#homeConfigurations.\"$*\".activationPackage"