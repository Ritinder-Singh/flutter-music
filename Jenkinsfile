// PixelPod CI/CD Pipeline
// Integrates with the ci-cd-rpi automation stack (Jenkins + Podman + registry.lan:5000)
//
// Required Jenkins plugins: Email Extension, HTML Publisher, JUnit
// Required Jenkins credentials:
//   zoho-smtp-creds  — Zoho SMTP username + password (Username/Password credential)
//   jenkins-api-token — Jenkins API token for production approval calls
//
// Environment variables (set in Jenkins job or .env on RPi):
//   NOTIFY_EMAIL   — recipient email address
//   STAGING_URL    — e.g. https://staging.pixelpod.yourdomain.com:8011
//   WEB_STAGING_DIR — host path for Flutter web files, default /var/pixelpod/web-staging
//   SERVER_URL_STAGING — full URL to staging API, e.g. http://192.168.x.x:8010
//   DEPLOY_CODEPHRASE — phrase to reply with to promote to prod (default: DEPLOY PROD)

pipeline {
    agent any

    options {
        buildDiscarder(logRotator(numToKeepStr: '10', artifactNumToKeepStr: '5'))
        timeout(time: 45, unit: 'MINUTES')
    }

    environment {
        FLUTTER_ROOT   = "${env.HOME}/flutter"
        REGISTRY       = 'registry.lan:5000'
        IMAGE_NAME     = 'pixelpod-server'
        GIT_SHA        = sh(returnStdout: true, script: 'git rev-parse --short HEAD').trim()
        STAGING_URL    = "${env.STAGING_URL ?: 'http://localhost:8011'}"
        NOTIFY_EMAIL   = "${env.NOTIFY_EMAIL ?: ''}"
        WEB_DIR        = "${env.WEB_STAGING_DIR ?: '/var/pixelpod/web-staging'}"
    }

    stages {

        // ── Flutter ──────────────────────────────────────────────────────────────

        stage('Flutter: pub get') {
            steps {
                dir('flutter') {
                    sh 'flutter pub get'
                }
            }
        }

        stage('Flutter: analyze') {
            steps {
                dir('flutter') {
                    // --fatal-warnings only (deprecation infos are not blocking)
                    sh 'flutter analyze --fatal-warnings'
                }
            }
        }

        stage('Flutter: tests + coverage') {
            steps {
                dir('flutter') {
                    sh '''
                        flutter test \
                            test/unit/ \
                            test/widget/ \
                            --coverage \
                            --reporter expanded
                    '''
                    // Convert lcov to HTML if genhtml is available
                    sh '''
                        if command -v genhtml >/dev/null 2>&1; then
                            genhtml coverage/lcov.info -o coverage/html --quiet
                        fi
                    '''
                }
            }
            post {
                always {
                    publishHTML([
                        reportDir:   'flutter/coverage/html',
                        reportFiles: 'index.html',
                        reportName:  'Flutter Coverage',
                        keepAll:     true,
                        allowMissing: true,
                    ])
                }
            }
        }

        stage('Flutter: UI screenshots') {
            steps {
                dir('flutter') {
                    sh 'flutter test --update-goldens test/screenshots/screenshot_test.dart --reporter expanded'
                }
            }
            post {
                always {
                    archiveArtifacts(
                        artifacts: 'flutter/test/screenshots/goldens/*.png',
                        allowEmptyArchive: true,
                        fingerprint: false,
                    )
                }
            }
        }

        // ── Python backend ───────────────────────────────────────────────────────

        stage('Python: install deps') {
            steps {
                dir('server') {
                    sh 'uv sync --group dev'
                }
            }
        }

        stage('Python: tests + coverage') {
            steps {
                sh '''
                    cd server
                    uv run pytest \
                        ../test/server/ \
                        -v \
                        --tb=short \
                        --cov=. \
                        --cov-report=html:htmlcov \
                        --cov-report=xml:coverage.xml \
                        --json-report \
                        --json-report-file=test-results.json \
                        --junit-xml=../test-results.xml
                '''
            }
            post {
                always {
                    junit allowEmptyResults: true, testResults: 'test-results.xml'
                    publishHTML([
                        reportDir:   'server/htmlcov',
                        reportFiles: 'index.html',
                        reportName:  'Python Coverage',
                        keepAll:     true,
                        allowMissing: true,
                    ])
                }
            }
        }

        // ── Build ────────────────────────────────────────────────────────────────

        stage('Flutter: build APK') {
            steps {
                dir('flutter') {
                    // Inject SERVER_URL_PROD into the config file before building
                    sh '''
                        if [ -n "$SERVER_URL_PROD" ]; then
                            echo "{\\"SERVER_URL\\": \\"$SERVER_URL_PROD\\"}" > config/production.json
                        fi
                        flutter build apk --release --dart-define-from-file=config/production.json
                    '''
                }
            }
            post {
                success {
                    archiveArtifacts(
                        artifacts: 'flutter/build/app/outputs/flutter-apk/app-release.apk',
                        fingerprint: true,
                    )
                }
            }
        }

        stage('Flutter: build web (staging)') {
            steps {
                dir('flutter') {
                    sh '''
                        if [ -n "$SERVER_URL_STAGING" ]; then
                            echo "{\\"SERVER_URL\\": \\"$SERVER_URL_STAGING\\"}" > config/staging.json
                        fi
                        flutter build web --release --dart-define-from-file=config/staging.json
                    '''
                }
            }
        }

        // ── Container image ──────────────────────────────────────────────────────

        stage('Build & push image') {
            when {
                branch 'main'
            }
            steps {
                dir('server') {
                    sh """
                        podman build \
                            -t ${REGISTRY}/${IMAGE_NAME}:staging \
                            -t ${REGISTRY}/${IMAGE_NAME}:${GIT_SHA} \
                            .
                        podman push ${REGISTRY}/${IMAGE_NAME}:staging
                        podman push ${REGISTRY}/${IMAGE_NAME}:${GIT_SHA}
                    """
                }
            }
        }

        // ── Deploy staging ───────────────────────────────────────────────────────

        stage('Deploy staging') {
            when {
                branch 'main'
            }
            steps {
                sh """
                    # Deploy Flutter web files
                    mkdir -p ${WEB_DIR}
                    cp -r flutter/build/web/. ${WEB_DIR}/

                    # Deploy staging containers
                    cd server
                    podman-compose -f docker-compose.staging.yml pull
                    podman-compose -f docker-compose.staging.yml up -d --remove-orphans
                """
            }
        }

        stage('Health check: staging') {
            when {
                branch 'main'
            }
            steps {
                sh '''
                    echo "Waiting for staging API to be ready..."
                    for i in $(seq 1 12); do
                        if curl -sf http://localhost:8010/dashboard > /dev/null; then
                            echo "Staging API healthy"
                            exit 0
                        fi
                        sleep 5
                    done
                    echo "Staging API did not come up in 60s"
                    exit 1
                '''
            }
        }

        // ── Production approval ──────────────────────────────────────────────────

        stage('Await production approval') {
            when {
                branch 'main'
            }
            steps {
                script {
                    def inputId = "promote-${BUILD_NUMBER}"
                    // Store the input ID so the IMAP watcher can reference it
                    writeFile file: '.jenkins-input-id', text: inputId

                    timeout(time: 24, unit: 'HOURS') {
                        input(
                            id: inputId,
                            message: "Deploy build #${BUILD_NUMBER} (${GIT_SHA}) to production?",
                            ok: 'Deploy to Production',
                        )
                    }
                }
            }
        }

        // ── Deploy production ────────────────────────────────────────────────────

        stage('Deploy production') {
            when {
                branch 'main'
            }
            steps {
                sh """
                    # Tag staging image as latest for production
                    podman tag \
                        ${REGISTRY}/${IMAGE_NAME}:${GIT_SHA} \
                        ${REGISTRY}/${IMAGE_NAME}:latest
                    podman push ${REGISTRY}/${IMAGE_NAME}:latest

                    # Deploy production
                    cd server
                    podman-compose pull
                    podman-compose up -d --remove-orphans
                """
            }
            post {
                success {
                    script {
                        if (env.NOTIFY_EMAIL) {
                            emailext(
                                to: env.NOTIFY_EMAIL,
                                subject: "[PixelPod] ✅ Production deployed — build #${BUILD_NUMBER}",
                                mimeType: 'text/html',
                                body: """
                                    <p>Build <strong>#${BUILD_NUMBER}</strong> (${GIT_SHA}) was successfully promoted to production.</p>
                                    <p><a href="${BUILD_URL}">View pipeline</a></p>
                                """,
                            )
                        }
                    }
                }
            }
        }
    }

    // ── Post-build notifications ─────────────────────────────────────────────────

    post {
        always {
            script {
                if (!env.NOTIFY_EMAIL) return

                def status       = currentBuild.result ?: 'SUCCESS'
                def statusColor  = (status == 'SUCCESS') ? '#27ae60' : '#e74c3c'
                def statusIcon   = (status == 'SUCCESS') ? '✅' : '❌'
                def isMain       = (env.BRANCH_NAME == 'main')

                // Collect coverage percentages from XML reports
                def pyCov   = _extractCoverage('server/coverage.xml')
                def dartCov = _extractDartCoverage('flutter/coverage/lcov.info')

                // Build screenshot img tags (Jenkins artifact URLs)
                def screenshots = _buildScreenshotHtml()

                // APK artifact URL
                def apkUrl = "${BUILD_URL}artifact/flutter/build/app/outputs/flutter-apk/app-release.apk"

                withCredentials([usernamePassword(
                    credentialsId: 'zoho-smtp-creds',
                    usernameVariable: 'ZOHO_USER',
                    passwordVariable: 'ZOHO_PASS',
                )]) {
                    emailext(
                        to: env.NOTIFY_EMAIL,
                        from: env.ZOHO_USER,
                        replyTo: env.NOTIFY_EMAIL,
                        subject: "[PixelPod] ${statusIcon} Build #${BUILD_NUMBER} — ${status} (${GIT_SHA})",
                        mimeType: 'text/html',
                        smtpHost: 'smtp.zoho.com',
                        smtpPort: '587',
                        useSsl: false,
                        useStartTls: true,
                        attachmentsPattern: 'flutter/test/screenshots/goldens/*.png',
                        body: """<!DOCTYPE html>
<html>
<head>
<meta charset="UTF-8">
<style>
  body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; background:#0a0a0a; color:#e0e0e0; margin:0; padding:0; }
  .container { max-width:640px; margin:0 auto; padding:24px; }
  .banner { background:${statusColor}; color:#fff; padding:16px 20px; border-radius:10px; margin-bottom:24px; }
  .banner h1 { margin:0; font-size:20px; }
  .banner p  { margin:4px 0 0; font-size:13px; opacity:0.85; }
  .card { background:#1c1c1e; border-radius:10px; padding:16px 20px; margin-bottom:16px; }
  .card h2 { margin:0 0 12px; font-size:14px; text-transform:uppercase; letter-spacing:0.5px; color:#8a8a8e; }
  table { width:100%; border-collapse:collapse; font-size:13px; }
  td, th { padding:6px 8px; text-align:left; }
  th { color:#8a8a8e; font-weight:500; border-bottom:1px solid #2c2c2e; }
  .pass { color:#27ae60; } .fail { color:#e74c3c; } .skip { color:#f39c12; }
  .cov  { font-size:28px; font-weight:700; color:#FF9500; }
  .btn  { display:inline-block; padding:10px 20px; border-radius:8px; text-decoration:none; font-weight:600; font-size:14px; }
  .btn-orange { background:#FF9500; color:#000; }
  .btn-blue   { background:#0a84ff; color:#fff; }
  .btn-green  { background:#27ae60; color:#fff; }
  .screenshots img { width:180px; border-radius:6px; margin:4px; border:1px solid #2c2c2e; }
  .code { background:#2c2c2e; border-radius:6px; padding:10px 14px; font-family:monospace; font-size:13px; color:#FF9500; }
  .divider { border:none; border-top:1px solid #2c2c2e; margin:16px 0; }
</style>
</head>
<body>
<div class="container">

  <div class="banner">
    <h1>${statusIcon} Build #${BUILD_NUMBER} — ${status}</h1>
    <p>Branch: ${BRANCH_NAME} &nbsp;·&nbsp; Commit: ${GIT_SHA} &nbsp;·&nbsp; ${new Date().format('dd MMM yyyy HH:mm')}</p>
  </div>

  <!-- Test results -->
  <div class="card">
    <h2>Test Results</h2>
    <table>
      <tr><th>Suite</th><th>Passed</th><th>Failed</th><th>Skipped</th></tr>
      <tr>
        <td>Python (pytest)</td>
        <td class="pass">${currentBuild.testResultAction?.passCount ?: '—'}</td>
        <td class="fail">${currentBuild.testResultAction?.failCount ?: '—'}</td>
        <td class="skip">${currentBuild.testResultAction?.skipCount ?: '—'}</td>
      </tr>
      <tr>
        <td>Flutter (widget + unit)</td>
        <td class="pass">—</td><td class="fail">—</td><td class="skip">—</td>
      </tr>
    </table>
    <p style="margin-top:12px;margin-bottom:0;">
      <a href="${BUILD_URL}testReport" style="color:#0a84ff;font-size:13px;">View full test report →</a>
    </p>
  </div>

  <!-- Coverage -->
  <div class="card">
    <h2>Code Coverage</h2>
    <table>
      <tr>
        <td><span class="cov">${pyCov}</span><br><span style="font-size:12px;color:#8a8a8e;">Python</span></td>
        <td><span class="cov">${dartCov}</span><br><span style="font-size:12px;color:#8a8a8e;">Flutter / Dart</span></td>
      </tr>
    </table>
    <p style="margin-top:12px;margin-bottom:0;">
      <a href="${BUILD_URL}Python_20Coverage" style="color:#0a84ff;font-size:13px;">Python report</a>
      &nbsp;·&nbsp;
      <a href="${BUILD_URL}Flutter_20Coverage" style="color:#0a84ff;font-size:13px;">Flutter report</a>
    </p>
  </div>

  <!-- UI Screenshots -->
  ${screenshots ? """
  <div class="card">
    <h2>UI Screenshots</h2>
    <div class="screenshots">
      ${screenshots}
    </div>
    <p style="margin-top:8px;margin-bottom:0;font-size:12px;color:#8a8a8e;">Screenshots also attached to this email.</p>
  </div>
  """ : ''}

  <!-- Downloads & links -->
  <div class="card">
    <h2>Downloads &amp; Links</h2>
    <p>
      <a href="${apkUrl}" class="btn btn-orange">⬇ Download APK</a>
      &nbsp;
      ${isMain ? "<a href='${STAGING_URL}' class='btn btn-blue'>🔗 View Staging</a>" : ''}
      &nbsp;
      <a href="${BUILD_URL}" class="btn btn-green" style="background:#2c2c2e;color:#e0e0e0;">📋 Pipeline Logs</a>
    </p>
  </div>

  <!-- Production approval -->
  ${isMain && status == 'SUCCESS' ? """
  <div class="card">
    <h2>Deploy to Production</h2>
    <p style="font-size:13px;color:#8a8a8e;">To promote this build to production, either:</p>
    <p><strong>Option A — click the button:</strong><br>
    <a href="${BUILD_URL}input" class="btn btn-green" style="margin-top:8px;display:inline-block;">🚀 Approve in Jenkins</a></p>
    <hr class="divider">
    <p><strong>Option B — reply to this email</strong> with the exact phrase:</p>
    <div class="code">DEPLOY PROD ${BUILD_NUMBER}</div>
    <p style="font-size:12px;color:#8a8a8e;margin-top:8px;">
      Only replies from this email address are accepted. Approval window: 24 hours.
    </p>
  </div>
  """ : ''}

  <p style="font-size:11px;color:#3a3a3c;text-align:center;margin-top:32px;">
    PixelPod CI &nbsp;·&nbsp; <a href="${BUILD_URL}" style="color:#3a3a3c;">Build #${BUILD_NUMBER}</a>
  </p>
</div>
</body>
</html>""",
                    )
                }
            }
        }
    }
}

// ── Helper functions ─────────────────────────────────────────────────────────

def _extractCoverage(String xmlPath) {
    try {
        def xml = readFile(xmlPath)
        def matcher = (xml =~ /line-rate="([0-9.]+)"/)
        if (matcher.find()) {
            def rate = matcher.group(1).toFloat()
            return "${(rate * 100).round()}%"
        }
    } catch (e) { /* file missing — tests may have failed */ }
    return 'N/A'
}

def _extractDartCoverage(String lcovPath) {
    try {
        def content = readFile(lcovPath)
        int lf = 0, lh = 0
        content.eachLine { line ->
            if (line.startsWith('LF:')) lf += line.substring(3).toInteger()
            if (line.startsWith('LH:')) lh += line.substring(3).toInteger()
        }
        return lf > 0 ? "${((lh / lf) * 100).round()}%" : 'N/A'
    } catch (e) {}
    return 'N/A'
}

def _buildScreenshotHtml() {
    try {
        def goldens = findFiles(glob: 'flutter/test/screenshots/goldens/*.png')
        return goldens.collect { f ->
            def name = f.name.replace('.png', '').replace('_', ' ')
            "<img src='${BUILD_URL}artifact/${f.path}' alt='${name}' title='${name}'>"
        }.join('\n      ')
    } catch (e) {}
    return ''
}
