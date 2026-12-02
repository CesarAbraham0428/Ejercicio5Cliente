# Ejercicio5Cliente — Frontend del Gestor de Proyectos

Microservicio **frontend** del sistema Gestor de Proyectos. Es una aplicación web con **Spring Boot 3.2.5**, **Thymeleaf** y **Bootstrap 5.3** (Java 21) que ofrece las pantallas de inicio de sesión, registro, proyectos, tareas y comentarios. No tiene base de datos propia: consume por HTTP el microservicio backend [Ejercicio5MyAPIGestor](https://github.com/CesarAbraham0428/Ejercicio5MyAPIGestor). La infraestructura y el despliegue en AWS están en [ejercicio5Infraestructura](https://github.com/CesarAbraham0428/ejercicio5Infraestructura).

## Configuración

La dirección del backend **no está escrita en el código**: se lee de la propiedad `backend.url` (`src/main/resources/application.properties`).

```properties
backend.url=${BACKEND_URL:http://localhost:8081}
```

Por defecto apunta a `http://localhost:8081` para desarrollo local. En otro entorno se define la variable de entorno `BACKEND_URL` (por ejemplo, `http://api:8081` dentro de Docker Compose) sin recompilar. El puerto del servidor es `${PORT:8080}`.

## Ejecución

Con el backend y su base de datos levantados (ver el README del backend):

```bash
./mvnw spring-boot:run
```

La aplicación queda en `http://localhost:8080` (se puede cambiar con `--server.port=...`).

## Pruebas y cobertura (JaCoCo)

34 pruebas JUnit, sin fallos. Las llamadas HTTP al backend se simulan con Mockito, por lo que las pruebas no requieren el backend corriendo.

```bash
./mvnw clean verify
```

El reporte HTML se genera en `target/site/jacoco/index.html`. En el CI se sube como *artifact* `reportes-pruebas-cobertura` de cada ejecución, y el CI falla si la cobertura de instrucciones baja del mínimo (`MIN_COVERAGE`, hoy 100 %).

![Reporte JaCoCo del frontend](docs/img/jacoco-frontend.png)

Cobertura del 100% en instrucciones (937), líneas (275) y métodos (96); el código no tiene ramas.

## Análisis de calidad (SonarQube Cloud)

El CI analiza el proyecto en SonarQube Cloud (SonarCloud) con `-Dsonar.qualitygate.wait=true`: si el *quality gate* falla, el job falla. Estado **Passed**: 0 incidencias de seguridad, fiabilidad y mantenibilidad, 100% de cobertura y 0.0% de duplicación. Los directorios `target`, `bin` y `node_modules` están excluidos del análisis (`sonar.exclusions`).

![Dashboard de SonarQube](docs/img/sonarqube.png)

*(Captura de una ejecución anterior con SonarQube local; el análisis vigente está en SonarQube Cloud.)* Sonar avisa de que las plantillas Thymeleaf no se indexan (`src/main/resources`), por lo que no se buscan XSS en ellas; es una limitación conocida del análisis.

## Seguridad (Semgrep)

El CI ejecuta Semgrep (SAST, reglas `p/java`, `p/javascript` y `p/owasp-top-ten`, con `--error`) en cada corrida y sube el reporte como *artifact* `reporte-semgrep`. El primer reporte encontró 20 hallazgos (18 por URLs `http://` escritas en el código y 2 por recursos de CDN sin `integrity`); se corrigieron y el reporte actual tiene **0 hallazgos**.

- [Reporte de Semgrep del frontend](reporte/Reporte_Semgrep_Frontend.json)

En el CI aparecieron además 7 hallazgos: 6 por acciones de GitHub referenciadas por etiqueta (ahora fijadas a *commit SHA*) y 1 por Actuator (`health,prometheus`), justificado con `nosemgrep` porque va en un puerto aparte (8092) que no se publica ni se abre en el firewall.

## CI/CD (GitHub Actions)

Workflow en [`.github/workflows/ci.yml`](.github/workflows/ci.yml); se ejecuta en cada `push` a `main`, en pull requests y a mano. Las pruebas E2E con Playwright (`package.json`) necesitan la app y la API corriendo, por eso no van en el CI.

| Job | Qué hace |
|---|---|
| `build-test` | `mvn verify` (Surefire + JaCoCo), verificación de cobertura mínima y análisis SonarQube Cloud con *quality gate* |
| `semgrep` | Escaneo SAST con Semgrep |
| `docker` | Construye la imagen (solo si pasan los dos anteriores) |
| `desplegar` | Solo en `main` y con los tres anteriores en verde: avisa al repo de infraestructura (`repository_dispatch`) para que ejecute el workflow **Desplegar** (`terraform apply` + prueba de carga con k6) |

Secretos necesarios en este repositorio (Settings → Secrets and variables → Actions):

- `SONAR_TOKEN`: token de SonarQube Cloud (sin él, el análisis se omite con un aviso). Las variables opcionales `SONAR_ORGANIZATION` y `SONAR_PROJECT_KEY` van en la pestaña *Variables*.
- `INFRA_DISPATCH_TOKEN`: token de grano fino con permiso *Contents: write* sobre `ejercicio5Infraestructura` (sin él, el job `desplegar` solo muestra una advertencia).

Cada despliegue disparado desde aquí reemplaza la instancia de AWS para bajar el código nuevo; los datos de la base de datos persisten en un disco aparte.
