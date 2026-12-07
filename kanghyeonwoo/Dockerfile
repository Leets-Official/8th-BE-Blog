# The jar is built beforehand (./gradlew bootJar) on the developer machine or the GitHub Actions runner,
# so this image only packages it. The EC2 server never runs Gradle.
FROM eclipse-temurin:21-jre
WORKDIR /opt/blog
COPY --chmod=0444 build/libs/app.jar app.jar
USER 10001:10001
EXPOSE 8080
HEALTHCHECK --interval=10s --timeout=3s --start-period=60s --retries=5 \
  CMD curl -fsS http://localhost:8080/actuator/health/readiness || exit 1
ENTRYPOINT ["java", "-jar", "app.jar"]
