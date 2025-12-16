# CI/CD Workflows Documentation

This document describes the continuous integration and deployment pipeline for MediAppsPlatform.

## Overview

The CI/CD system uses GitHub Actions with separate workflows for each environment and automated release management through release-please.

### Testing Strategy

- **Unit Tests + Linting + Formatting (ci.yml):** Run on all PRs, main branch pushes, and before staging/production deployments
- **E2E Tests (playwright.yml):** Run independently on PRs and main branch pushes, **not integrated** into deployment workflows
- **Deployment Philosophy:** Deployments rely on CI tests (unit, linting, formatting) while E2E tests validate PRs before merge

## Workflow Architecture

```
1. Regular PR merged to main
    │
    ├─► ci.yml (unit tests, linting, formatting)
    │
    ├─► playwright.yml (E2E tests - runs independently)
    │
    ├─► release-dev.yml (auto deploy)
    │   └─► Deploy to Dev environment (no CI tests)
    │
    └─► release-please.yml
            └─► Creates/updates release PR
                (no deployment yet)

2. Release PR merged to main
    │
    └─► release-please.yml
            │
            └─► Creates v* tag (e.g., v1.2.3)
                    │
                    └─► Tag push triggers release-staging.yml
                            ├─► ci.yml (unit tests, linting, formatting)
                            └─► Deploy to Staging environment
                                    │
                                    └─► release-production.yml (scheduled/manual)
                                        ├─► Daily at 2PM Sydney time
                                        ├─► Checks for new releases
                                        ├─► ci.yml (unit tests, linting, formatting)
                                        ├─► Requires approval
                                        └─► Production deployment
```

## Workflows

The CI/CD system uses **reusable workflows** for modularity and maintainability. The core testing workflow (ci.yml) can be called by multiple deployment workflows, eliminating code duplication.

### Reusable Workflows

### 1. ci.yml - Continuous Integration (Reusable)

**Triggers:**
- Push to `main` branch
- Pull requests to `main` branch
- Called by deployment workflows via `workflow_call`

**Inputs:**
- `ref` (optional): Git ref to checkout and test (defaults to trigger ref)

**Actions:**
- Checks out specified ref
- Installs Elixir and dependencies
- Compiles with warnings as errors
- Checks code formatting
- Runs Credo (static analysis)
- Runs unit test suite

**Notes:**
- Reusable workflow that can be called by other workflows
- Ensures code quality before any deployment
- Used by: release-staging.yml, release-production.yml
- **Critical:** Always pass `ref` input when calling from deployment workflows to test the correct code

### 2. playwright.yml - E2E Tests (Standalone)

**Triggers:**
- Push to `main` or `master` branch
- Pull requests to `main` or `master` branch
- Supports `workflow_call` for future integration

**Inputs:**
- `ref` (optional): Git ref to checkout and test (defaults to trigger ref)

**Actions:**
- Checks out specified ref
- Sets up PostgreSQL database
- Installs Elixir dependencies
- Starts Phoenix server in dev mode
- Installs Node.js and Playwright
- Runs Playwright E2E test suite
- Uploads test reports as artifacts (30 day retention)

**Notes:**
- Currently runs independently on PRs and pushes to main/master
- **Not integrated** into deployment workflows (staging/production)
- Configured as reusable workflow for future integration
- E2E testing happens on PR validation, not deployment pipelines

### Release & Deployment Workflows

### 3. release-please.yml - Release Management

**Triggers:**
- Push to `main` branch

**Actions:**
- **On regular PR merge to main:**
  - Creates or updates a release PR
  - Updates CHANGELOG.md based on conventional commits
  - Bumps version in relevant files
  - Does NOT trigger any deployment

- **On release PR merge to main:**
  - Creates GitHub release with tag (e.g., v1.2.3)
  - Tag push automatically triggers staging deployment workflow

**Configuration:**
- Uses Elixir release type
- Follows semantic versioning
- Changelog sections: Features, Bug Fixes, Performance, etc.

**Important:**
- Release-please only manages releases and tags
- Does NOT directly trigger staging deployment
- Staging deployment is triggered by the `v*` tag push event

### 4. release-dev.yml - Dev Environment Deployment

**Triggers:**
- Push to `main` branch
- Tags matching `dev-*`

**Flow:**
1. Creates GitHub deployment record
2. Compiles for production
3. Deploys to dev environment (TODO: add AWS commands)
4. Updates deployment status

**Environment:** dev

**Notes:**
- Does NOT run CI tests (relies on separate ci.yml workflow that runs on push to main)
- Fast deployment for rapid development iteration
- Dev environment is for testing unreleased features

### 5. release-staging.yml - Staging Environment Deployment

**Triggers:**
- Push tags matching `v*` (e.g., v1.2.3)
- Push tags matching `staging-*` (e.g., staging-hotfix)

**Flow:**
1. Calls `ci.yml` workflow (unit tests, linting, formatting)
2. Creates GitHub deployment record
3. Compiles for production
4. Deploys to staging environment (TODO: add AWS commands)
5. Updates deployment status

**Environment:** staging

**Notes:**
- Automatically triggered when release-please creates a `v*` tag
- Supports manual deployments via `staging-*` tags
- Uses reusable ci.yml workflow for testing
- E2E tests run separately via playwright.yml on PRs, not during deployment

### 6. release-production.yml - Production Environment Deployment

**Triggers:**
- Push tags matching `production-*`
- **Scheduled:** Daily at 2:00 PM Sydney time (03:00 UTC)
- **Manual:** workflow_dispatch (GitHub Actions UI)

**Flow:**

**For tag push (`production-*`):**
1. Immediately sets the pushed tag as deployment target
2. Calls `ci.yml` workflow (unit tests, linting, formatting)
3. Waits for approval (see Environment Protection)
4. Creates GitHub deployment record
5. Deploys to production (TODO: add AWS commands)
6. Updates deployment status

**For scheduled/manual triggers:**
1. **Check for new release:**
   - Finds latest `v*` tag
   - Queries GitHub Deployments API for last production deployment
   - Compares to determine if new version exists
   - Skips if already deployed
2. **If new release found:**
   - Calls `ci.yml` workflow (unit tests, linting, formatting)
   - Waits for approval (see Environment Protection)
   - Creates GitHub deployment record
   - Deploys to production (TODO: add AWS commands)
   - Updates deployment status

**Environment:** production

**Notes:**
- Uses reusable ci.yml workflow for testing
- Tag triggers (`production-*`) always deploy, bypassing release checks
- Smart scheduling: only deploys when new release is available
- Requires approval for ALL deployment triggers (tag, scheduled, manual)
- Manual trigger supports specific version deployment via input
- E2E tests run separately via playwright.yml on PRs, not during deployment

## Environment Tag Patterns

Environments support deployment via git tags:

| Environment | Tag Pattern | Example | Notes |
|------------|-------------|---------|-------|
| **Dev** | `dev-*` | `dev-hotfix-123` | Manual dev deployments only (rare) |
| **Staging** | `v*` or `staging-*` | `v1.2.3` or `staging-hotfix` | `v*` from release-please, `staging-*` for manual |
| **Production** | `production-*` | `production-v1.2.3` | Manual override only, requires approval |

**Usage:**
```bash
# Deploy to dev (manual override - rare)
git tag dev-hotfix-urgent
git push origin dev-hotfix-urgent

# Deploy to staging (automatic via release-please)
# Just merge the release-please PR - v* tag is created automatically

# Deploy to staging (manual)
git tag staging-hotfix-123
git push origin staging-hotfix-123

# Deploy to production (manual override)
git tag production-v1.2.3
git push origin production-v1.2.3
```

**Note:** Most deployments happen automatically:
- Dev: automatic on push to main
- Staging: automatic when release PR is merged (creates `v*` tag)
- Production: scheduled daily or manual via workflow_dispatch

## Environment Protection & Approval

### Production Approval Setup

To enable the hybrid approval flow for production:

1. Go to repository **Settings** → **Environments**
2. Create/configure **production** environment
3. Add **Required reviewers:**
   - Select team members who can approve deployments
   - Recommended: at least 2 reviewers

4. **Optional settings:**
   - **Wait timer:** Add delay before deployment (e.g., 30 minutes)
   - **Deployment branches:** Restrict to specific branches/tags
   - **Environment secrets:** Add production-specific secrets

### How Approval Works

**Scheduled Deployment (2PM Sydney time):**
1. Workflow runs automatically
2. Detects new `v1.2.3` tag available
3. Runs CI checks
4. **Pauses at deploy job** with status "Waiting for approval"
5. Sends notification to configured reviewers
6. Reviewer logs into GitHub:
   - Reviews changes in CHANGELOG and code
   - Clicks "Approve deployment" or "Reject"
7. If approved: deployment proceeds
8. If rejected: workflow fails
9. If no response within timeout: workflow times out (configurable)

**Manual Deployment:**
- Same approval process
- Can specify exact version to deploy

## Deployment Tracking

All workflows use GitHub Deployments API to track:
- What version is deployed to each environment
- Deployment status (success/failure)
- Deployment history and timeline
- Environment URLs

**View deployments:**
- Repository page → **Environments** tab
- Shows current state of dev, staging, production
- Click environment to see deployment history

## Commit Convention

Use conventional commits to automatically generate changelog and version bumps:

```
feat: add user profile page          → Minor version bump (0.1.0 → 0.2.0)
fix: correct login validation         → Patch version bump (0.1.0 → 0.1.1)
feat!: redesign authentication API    → Major version bump (0.1.0 → 1.0.0)
chore: update dependencies            → No version bump (in changelog)
docs: improve README                  → No version bump (in changelog)
```

**Format:**
```
<type>(<scope>): <description>

[optional body]

[optional footer]
```

**Types:**
- `feat`: New feature
- `fix`: Bug fix
- `perf`: Performance improvement
- `refactor`: Code refactoring
- `docs`: Documentation changes
- `style`: Code style changes
- `test`: Test additions/changes
- `chore`: Maintenance tasks
- `ci`: CI/CD changes

## Release Process

### Automatic Release Flow

1. **Develop and merge feature PRs to main:**
   ```bash
   git checkout -b feature/new-feature
   # Make changes
   git commit -m "feat: add new feature"
   git push origin feature/new-feature
   # Create PR, get approval, merge to main
   ```
   **Result:** Dev deploys immediately, release-please creates/updates release PR

2. **Release-please creates/updates release PR:**
   - Automatically generated after merge to main
   - Updates CHANGELOG.md
   - Bumps version in mix.exs
   - Review the PR to verify changes
   - **No staging deployment yet!**

3. **Review and merge the release PR:**
   - Review changelog and version bump
   - Merge the release PR to main
   - release-please creates `v1.2.3` tag automatically
   - **Tag push triggers staging deployment immediately**

4. **Production deployment:**
   - Scheduled for next day at 2PM Sydney time
   - Requires approval before deploying

**Summary:**
- **Regular PR → main:** Dev deploys, release PR created
- **Release PR → main:** Staging deploys, production scheduled

### Manual Production Deployment

There are three ways to deploy to production manually:

#### Option 1: Via GitHub Actions UI

1. Go to **Actions** → **Deploy to Production**
2. Click **Run workflow**
3. Optionally specify version tag (e.g., `v1.2.3`)
4. Click **Run workflow**
5. Workflow will pause for approval
6. Approve the deployment

#### Option 2: Via Git Tag

```bash
# Create and push a production tag
git tag production-v1.2.3
git push origin production-v1.2.3

# Workflow will automatically trigger and pause for approval
```

#### Option 3: Wait for Scheduled Deployment

- Automatic deployment runs daily at 2PM Sydney time
- Will deploy latest release if not already deployed
- Still requires approval

### Emergency Rollback

To rollback production to a previous version:

**Option 1: Via workflow_dispatch**
1. Go to **Actions** → **Deploy to Production**
2. Click **Run workflow**
3. Specify previous version tag (e.g., `v1.2.2`)
4. Approve the deployment

**Option 2: Via production tag**
```bash
git tag production-rollback-v1.2.2
git push origin production-rollback-v1.2.2
```

## AWS Deployment Setup

Each deployment workflow has placeholder TODO comments for AWS deployment commands. When ready to deploy:

1. **Add AWS credentials to GitHub Secrets:**
   - `AWS_REGION`
   - `AWS_ACCOUNT_ID`
   - `ECR_REPOSITORY`
   - Other AWS-specific secrets

2. **Uncomment AWS deployment commands in workflows:**
   - ECR login
   - Docker build and push
   - ECS/EKS service update

3. **Update environment URLs:**
   - Dev: `https://dev.mediapps.example.com`
   - Staging: `https://staging.mediapps.example.com`
   - Production: `https://app.mediapps.example.com`

## Troubleshooting

### CI fails on push to main

- Check test failures in ci.yml workflow
- Fix issues locally: `mix precommit`
- Push fixes to PR before merging

### Release-please not creating PR

- Ensure commits follow conventional commit format
- Check that commits since last release have version-bumping types
- Verify release-please-config.json is valid

### Staging not deploying after release

- Verify that release-please created the `v*` tag successfully
- Check that tag was pushed to the repository
- Check staging workflow runs triggered by tag push
- Look for errors in the staging workflow logs

### Production not deploying on schedule

- Check if new release exists since last deployment
- Verify cron schedule matches intended time
- Review check-new-release job output

### Deployment stuck on "Waiting for approval"

- Check repository Settings → Environments → production
- Verify reviewers are configured
- Approver must click "Approve deployment" in Actions UI