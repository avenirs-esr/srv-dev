# CAS of Avenirs: the Apereo CAS overlay (cas-overlay-template, branch 8.0, files vendored here)
# with the FER/SAML code of src/. Published by the CI of srv-dev (.github/workflows/cas-image.yaml)
# as ghcr.io/avenirs-esr/avenirs-cas. The server-specific values and the secrets are read from
# environment variables at startup (etc/cas/config/cas.properties), nothing is baked per server.
ARG BASE_IMAGE="eclipse-temurin:25-jdk"

# The war does not depend on the platform: built once, natively, for every target platform.
FROM --platform=$BUILDPLATFORM $BASE_IMAGE AS overlay

WORKDIR /cas-overlay
COPY ./gradle/ gradle/
COPY ./gradlew ./settings.gradle ./build.gradle ./gradle.properties ./lombok.config ./
RUN mkdir -p ~/.gradle \
    && echo "org.gradle.daemon=false" >> ~/.gradle/gradle.properties \
    && echo "org.gradle.configureondemand=true" >> ~/.gradle/gradle.properties \
    && chmod 750 ./gradlew \
    && ./gradlew --version
COPY ./src src/
RUN ./gradlew clean build --parallel --no-daemon

FROM $BASE_IMAGE AS cas

LABEL org.opencontainers.image.source="https://github.com/avenirs-esr/srv-dev"
LABEL org.opencontainers.image.description="Apereo CAS of Avenirs (FER/SAML)"

RUN mkdir -p /etc/cas/config /etc/cas/services /etc/cas/saml /cas-overlay
COPY --from=overlay /cas-overlay/build/libs/cas.war /cas-overlay/
COPY etc/cas/ /etc/cas/
COPY --chmod=755 entrypoint.sh /usr/local/bin/cas-entrypoint.sh

EXPOSE 8080 8443
WORKDIR /cas-overlay
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75"
ENTRYPOINT ["/usr/local/bin/cas-entrypoint.sh"]
