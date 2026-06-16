#
# (c) Copyright IBM Corp. 2025
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#

LOCAL_PLAY_FRONT := front
LOCAL_PLAY_BACK := back
CERT := osocerts

$(addsuffix .key,$(addprefix $(CERT)/,oso-ca app user)): $(CERT)/%.key:
	openssl genrsa -out $@ 4096
	chmod 0600 $@

$(CERT)/%.csr: $(CERT)/%.key
	openssl req -key $< -new -out $@ -nodes -subj '/C=US/O=IBM OSO/CN=$*/'

$(CERT)/%.crt: $(CERT)/%.csr $(CERT)/ext
	openssl x509 -req -in $< \
		$(if $(findstring oso-ca,$*),-signkey $(CERT)/oso-ca.key,-CAkey $(CERT)/oso-ca.key -CA $(CERT)/oso-ca.crt) \
		-CAcreateserial -out $@ -days 365 \
		-extensions v3_$(if $(findstring oso-ca,$*),ca,crt) -extfile $(word 2,$^)

APP_NAME ?= fb
APP_ENTRY ?= oso.framework.plugin:create_app
PLUGIN_APP ?= fb.plugin:FBPlugin
REGEN_CM ?= n
ifeq ($(REGEN_CM),y)
.PHONY: $(LOCAL_PLAY)/cm.yaml
endif

network:
	@podman network exists  frontnet 2>/dev/null || podman network create --subnet 199.168.32.1/19 frontnet
	@podman network exists  backnet 2>/dev/null || podman network create --subnet 199.168.96.1/19 backnet

$(LOCAL_PLAY_FRONT)/cm-front.yaml: $(addprefix $(CERT)/,oso-ca.crt app.key app.crt user.key user.crt)
	printf "%s\n" \
		'apiVersion: v1' \
		'kind: ConfigMap' \
		'metadata:' \
		'  name: contract.config.map' \
		'data:' \
		'  app__name: $(APP_NAME)' \
		'  mode: FRONTEND_PLUGIN' \
		'  app__entry: $(APP_ENTRY)' \
		'  app__root: /app-root' \
		'  auth__parsers__0__type: "oso.framework.auth.mtls"' \
		'  CONFIRMATION_FINGERPRINT: "'"$$(awk '{ print $$2 }' <(ssh-keygen -lf $(word 4,$^)))"'"' \
		'  auth__parsers__0__allowlist: |' \
		'    { "component": [' \
		'      "'"$$(awk '{ print $$2 }' <(ssh-keygen -lf $(word 2,$^)))"'", ' \
		'      "'"$$(awk '{ print $$2 }' <(ssh-keygen -lf $(word 4,$^)))"'"' \
		'    ]}' \
		'  plugin__application: $(PLUGIN__APPLICATION)' \
		'  plugin__mode: $(PLUGIN__MODE)' \
                $(if $(filter backend,$(PLUGIN__MODE)),$(PLUGIN_ADDON_LINES)) \
                $(if $(filter frontend,$(PLUGIN__MODE)),$(FRONTEND_LINES)) \
		'  logging__level: debug' \
		'  certs__ca: |' \
		"$$(awk '{ print "    "$$0 }' $<)" \
		'  certs__app_key: |' \
		"$$(awk '{ print "    "$$0 }' $(word 2,$^))" \
		'  certs__app_crt: |' \
		"$$(awk '{ print "    "$$0 }' $(word 3,$^))" \
	> $@

$(LOCAL_PLAY_BACK)/cm-back.yaml: $(addprefix $(CERT)/,oso-ca.crt app.key app.crt user.key user.crt)
	printf "%s\n" \
		'apiVersion: v1' \
		'kind: ConfigMap' \
		'metadata:' \
		'  name: contract.config.map' \
		'data:' \
		'  app__name: $(APP_NAME)' \
		'  mode: BACKEND_PLUGIN' \
		'  app__entry: $(APP_ENTRY)' \
		'  app__root: /app-root' \
		'  auth__parsers__0__type: "oso.framework.auth.mtls"' \
		'  BRIDGE_FINGERPRINT: "'"$$(awk '{ print $$2 }' <(ssh-keygen -lf $(word 4,$^)))"'"' \
		'  auth__parsers__0__allowlist: |' \
		'    { "component": [' \
		'      "'"$$(awk '{ print $$2 }' <(ssh-keygen -lf $(word 2,$^)))"'", ' \
		'      "'"$$(awk '{ print $$2 }' <(ssh-keygen -lf $(word 4,$^)))"'"' \
		'    ]}' \
		'  plugin__application: $(PLUGIN__APPLICATION)' \
		'  plugin__mode: $(PLUGIN__MODE)' \
                $(if $(filter backend,$(PLUGIN__MODE)),$(PLUGIN_ADDON_LINES)) \
                $(if $(filter frontend,$(PLUGIN__MODE)),$(FRONTEND_LINES)) \
		'  logging__level: debug' \
		'  certs__ca: |' \
		"$$(awk '{ print "    "$$0 }' $<)" \
		'  certs__app_key: |' \
		"$$(awk '{ print "    "$$0 }' $(word 2,$^))" \
		'  certs__app_crt: |' \
		"$$(awk '{ print "    "$$0 }' $(word 3,$^))" \
	> $@

.PHONY: play-local-up play-local-down play-local-reload

TMP_DIR := /tmp/podman-tmp
USER_ID := $(shell id -u)
GROUP_ID := $(shell id -g)

play-local-down: $(LOCAL_PLAY)/play.yaml
	set -e; \
	podman kube down $< 2> /dev/null || true; \
	podman pod rm local 2> /dev/null || true; \
	podman volume rm local 2> /dev/null || true

play-local-up: $(LOCAL_PLAY)/play.yaml $(LOCAL_PLAY)/cm.yaml 
	set -e; \
	mkdir -p $(TMP_DIR); \
	sudo chown -R $(USER_ID):$(GROUP_ID) $(TMP_DIR); \
	export TMPDIR=$(TMP_DIR); \
	podman kube down $(LOCAL_PLAY)/play.yaml 2> /dev/null || true; \
	podman volume rm local 2> /dev/null || true; \
	podman play kube  --configmap $(LOCAL_PLAY)/cm.yaml $(LOCAL_PLAY)/play.yaml

front-up: $(LOCAL_PLAY_FRONT)/cm-front.yaml
	@podman kube play --configmap $(LOCAL_PLAY_FRONT)/cm-front.yaml --network frontnet $(LOCAL_PLAY_FRONT)/play-frontend.yml
	@podman pod logs -f front

back-up: $(LOCAL_PLAY_BACK)/cm-back.yaml
	@cd $(LOCAL_PLAY_BACK) && \
	podman kube play --configmap cm-back.yaml --network backnet play-backend.yml && \
	podman pod logs -f back

front-down: 
	@podman kube down $(LOCAL_PLAY_FRONT)/play-frontend.yml

back-down: 
	@podman kube down $(LOCAL_PLAY_BACK)/play-backend.yml

front-log:
	@echo "=== Frontend Pod ===" && podman pod logs front || true
