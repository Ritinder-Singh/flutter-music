// PixelPod CI/CD Pipeline
// Targets: Raspberry Pi running Jenkins
//
// Prerequisites on the Jenkins node:
//   - Flutter SDK on PATH (flutter, dart)
//   - Python 3.11+ on PATH
//   - uv on PATH (https://docs.astral.sh/uv/)
//   - Android SDK (optional — for APK build stage)

pipeline {
    agent any

    environment {
        FLUTTER_ROOT  = "${env.HOME}/flutter"
        PYTHON_VENV   = "${env.WORKSPACE}/server/.venv"
    }

    stages {

        // ── Flutter ──────────────────────────────────────────────────────────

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
                    sh 'flutter analyze --fatal-infos'
                }
            }
        }

        stage('Flutter: unit + widget tests') {
            steps {
                dir('flutter') {
                    sh '''
                        flutter test \
                            test/unit/ \
                            test/widget/ \
                            --reporter expanded
                    '''
                }
            }
            post {
                always {
                    echo 'Flutter unit + widget tests complete'
                }
            }
        }

        stage('Flutter: integration tests') {
            // Only run when a device/emulator is available
            // Set FLUTTER_INTEGRATION=true in Jenkins job config to enable
            when {
                environment name: 'FLUTTER_INTEGRATION', value: 'true'
            }
            steps {
                dir('flutter') {
                    sh 'flutter test test/integration/ --reporter expanded'
                }
            }
        }

        // ── Python backend ───────────────────────────────────────────────────

        stage('Python: install deps') {
            steps {
                dir('server') {
                    sh 'uv sync --group dev'
                }
            }
        }

        stage('Python: tests') {
            steps {
                sh '''
                    cd server
                    uv run pytest \
                        ../test/server/ \
                        -v \
                        --tb=short
                '''
            }
            post {
                always {
                    echo 'Python tests complete'
                }
            }
        }

        // ── Build ─────────────────────────────────────────────────────────────

        stage('Flutter: build APK') {
            when {
                anyOf {
                    branch 'main'
                    environment name: 'FORCE_BUILD', value: 'true'
                }
            }
            steps {
                dir('flutter') {
                    sh 'flutter build apk --release'
                }
            }
            post {
                success {
                    archiveArtifacts artifacts: 'flutter/build/app/outputs/flutter-apk/app-release.apk',
                                     fingerprint: true
                }
            }
        }

    }

    post {
        failure {
            echo 'Pipeline failed — check logs above.'
        }
        success {
            echo 'All checks passed!'
        }
    }
}
