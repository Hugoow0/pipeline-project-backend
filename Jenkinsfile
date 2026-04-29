pipeline {
    agent { label 'jenkins-worker-1' }

    parameters {
        string(name: 'APP_NAME',             defaultValue: 'crisisview-api',         description: 'Nom du projet (Sonar + Docker)')
        string(name: 'DOCKERHUB_NAMESPACE',  defaultValue: 'armen00', description: 'Namespace DockerHub')
        string(name: 'DOCKERHUB_REPO_NAME',  defaultValue: 'crisisview-api',         description: 'Nom du repo DockerHub')
        string(name: 'DEPLOY_HOST',          defaultValue: '192.168.56.102',         description: 'IP de la VM Backend')
        string(name: 'DEPLOY_USER',          defaultValue: 'deploy',                 description: 'Utilisateur SSH')
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
            }
        }

        stage('Install Dependencies') {
            steps {
                sh 'npm ci'
            }
        }

        stage('Run Tests') {
            steps {
                sh 'npm test || true'
            }
        }

        stage('SonarQube Analysis') {
            steps {
                withSonarQubeEnv('SonarQube') {
                    script {
                        def scannerHome = tool 'SonarScanner'
                        sh """
                            ${scannerHome}/bin/sonar-scanner \
                                -Dsonar.projectKey=${params.APP_NAME} \
                                -Dsonar.sources=. \
                                -Dsonar.exclusions=**/node_modules/**,**/coverage/**,**/__tests__/**,**/*.test.js \
                                -Dsonar.host.url=http://sonarqube:9000
                        """
                    }
                }
            }
        }

        stage('Quality Gate') {
            steps {
                timeout(time: 5, unit: 'MINUTES') {
                    waitForQualityGate abortPipeline: false
                }
            }
        }

        stage('Docker Build & Push') {
            steps {
                script {
                    withCredentials([usernamePassword(credentialsId: 'dockerhub-credentials', usernameVariable: 'DH_USER', passwordVariable: 'DH_PWD')]) {
                        def commit = sh(script: 'git rev-parse --short HEAD', returnStdout: true).trim()
                        def tag = "${env.BUILD_NUMBER}-${commit}"
                        def namespace = params.DOCKERHUB_NAMESPACE
                        def repoName = params.DOCKERHUB_REPO_NAME

                        sh 'echo "$DH_PWD" | sudo docker login -u "$DH_USER" --password-stdin'

                        sh """
                            sudo docker build \
                                -f ${env.WORKSPACE}/Dockerfile \
                                -t ${namespace}/${repoName}:${tag} \
                                -t ${namespace}/${repoName}:latest \
                                ${env.WORKSPACE}
                            sudo docker push ${namespace}/${repoName}:${tag}
                            sudo docker push ${namespace}/${repoName}:latest
                        """

                        sh 'sudo docker logout'
                        echo "Image poussée : ${namespace}/${repoName}:${tag} et :latest"
                    }
                }
            }
        }

        stage('Deploy to VM') {
            steps {
                script {
                    sshagent(['deploy-ssh-credential-id']) {
                        withCredentials([usernamePassword(credentialsId: 'dockerhub-credentials', usernameVariable: 'DH_USER', passwordVariable: 'DH_PWD')]) {
                            sh """
                                # Préparer le dossier sur la VM
                                ssh -o StrictHostKeyChecking=no ${params.DEPLOY_USER}@${params.DEPLOY_HOST} "mkdir -p /opt/${params.APP_NAME}"

                                # Copier le docker-compose.yml
                                scp -o StrictHostKeyChecking=no docker-compose.yml ${params.DEPLOY_USER}@${params.DEPLOY_HOST}:/opt/${params.APP_NAME}/docker-compose.yml

                                # Déployer sur la VM
                                ssh -o StrictHostKeyChecking=no ${params.DEPLOY_USER}@${params.DEPLOY_HOST} "
                                    echo '${DH_PWD}' | docker login -u '${DH_USER}' --password-stdin
                                    cd /opt/${params.APP_NAME} && \
                                    docker compose pull && \
                                    docker compose up -d
                                    docker logout
                                "
                            """
                        }
                    }
                }
            }
        }
    }

    post {
        success {
            echo "Pipeline ${params.APP_NAME} terminée avec succès."
        }
        failure {
            echo "Pipeline ${params.APP_NAME} a échoué."
        }
    }
}