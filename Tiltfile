# Local dev loop (F0.2): builds both images, deploys the production Helm chart with local values.
# Start with: bash deploy/local/up.sh   (or: tilt up, once the k3d cluster exists)
allow_k8s_contexts('k3d-rankforge')
update_settings(k8s_upsert_timeout_secs=300)

docker_build('rankforge-api', '.', dockerfile='apps/api/Dockerfile',
             only=['pyproject.toml', 'uv.lock', 'apps/api', 'packages'])
docker_build('rankforge-web', '.', dockerfile='apps/web/Dockerfile',
             only=['apps/web/package.json', 'apps/web/package-lock.json', 'apps/web/app',
                   'apps/web/next.config.ts', 'apps/web/tsconfig.json', 'apps/web/next-env.d.ts',
                   'apps/web/eslint.config.mjs'])

k8s_yaml(helm('deploy/helm/app', name='rankforge', namespace='app',
              values=['deploy/helm/app/values-local.yaml']))

k8s_resource('migrate', labels=['app'])  # alembic upgrade head; the API waits for it
k8s_resource('seed', labels=['app'], resource_deps=['migrate'])  # Helm runs it post-install; Tilt after migrate
k8s_resource('api', port_forwards='18000:8000', labels=['app'], resource_deps=['migrate'])
k8s_resource('web', port_forwards='13000:3000', labels=['app'])
