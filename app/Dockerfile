# The same file serves Jenkins and GitHub Actions, so both build and test
# the application in exactly the same way.

# Stage 1: source. The Maven downloads live in a build cache (see the --mount
# lines below), so on Jenkins only the first build downloads them.
FROM maven:3.9-eclipse-temurin-8 AS source
WORKDIR /build
COPY pom.xml .
COPY src ./src

# Stage 2: unit tests. A failing test fails the pipeline here.
FROM source AS test
RUN --mount=type=cache,target=/root/.m2 mvn -B -ntp test

# Only the test reports, so the CI server can copy them out
FROM scratch AS test-reports
COPY --from=test /build/target/surefire-reports/ /

# Stage 3: package. The tests already ran in the stage above.
FROM source AS package
RUN --mount=type=cache,target=/root/.m2 mvn -B -ntp package -DskipTests \
    && mkdir /webapp && cd /webapp && jar -xf /build/target/vprofile-v2.war

# Stage 4: runtime only, as an unprivileged user
FROM tomcat:9-jre8-temurin-jammy AS runtime
RUN rm -rf /usr/local/tomcat/webapps/* /usr/local/tomcat/webapps.dist \
    && groupadd --gid 10001 tomcat \
    && useradd --uid 10001 --gid tomcat --no-create-home --shell /usr/sbin/nologin tomcat \
    && mkdir -p /usr/local/tomcat/tmpFiles /usr/local/tomcat/conf/Catalina/localhost \
    && sed -i 's/<Server port="8005"/<Server port="-1"/' /usr/local/tomcat/conf/server.xml \
    && cd /usr/local/tomcat \
    && chown -R tomcat:tomcat logs temp work tmpFiles conf/Catalina \
    && chmod -R a+rX conf
COPY --from=package /webapp /usr/local/tomcat/webapps/ROOT
ARG APP_VERSION=local
ENV APP_VERSION=${APP_VERSION}
USER 10001:10001
EXPOSE 8080
CMD ["catalina.sh", "run"]
