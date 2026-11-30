# Imagen de produccion (Render y docker compose). Maven + Spring Boot, Java 21.
FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /app
COPY pom.xml .
RUN mvn -q dependency:go-offline
COPY src ./src
RUN mvn -q package -DskipTests

FROM eclipse-temurin:21-jre
WORKDIR /app
RUN useradd -r app
# Agente OpenTelemetry (trazas). Queda inactivo hasta que el compose de monitoreo lo agrega a JAVA_TOOL_OPTIONS.
ADD --chmod=644 https://github.com/open-telemetry/opentelemetry-java-instrumentation/releases/download/v2.10.0/opentelemetry-javaagent.jar /app/opentelemetry-javaagent.jar
USER app
COPY --from=build /app/target/*.jar app.jar
# El plan gratuito de Render tiene 512 MB: limita el heap y usa el GC mas ligero.
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=70 -XX:+UseSerialGC"
ENTRYPOINT ["java", "-jar", "app.jar"]
