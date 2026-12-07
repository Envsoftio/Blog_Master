<template>
  <div class="settings-page page-stack">
    <div class="page-heading settings-heading">
      <p>Manage domains, publishing defaults, and project status.</p>
      <button class="button button--compact" type="button" :disabled="pending || mutationPending || impactPending" @click="refresh">
        <RefreshCw :size="16" :class="{ spin: pending }" aria-hidden="true" />
        Refresh
      </button>
    </div>

    <p v-if="errorMessage" class="ui-alert ui-alert--danger" role="alert">{{ errorMessage }}</p>
    <p v-if="successMessage" class="ui-alert ui-alert--success" role="status">{{ successMessage }}</p>

    <div v-if="pending" class="surface settings-loading" role="status" aria-busy="true">
      <LoaderCircle class="spin" :size="18" aria-hidden="true" />
      Loading project settings…
    </div>

    <div v-else-if="project" class="settings-layout">
      <form class="surface settings-form" aria-label="Project configuration" @submit.prevent="saveProject">
        <fieldset :disabled="!canManageProject || mutationPending">
          <section class="settings-group" aria-labelledby="settings-general">
            <h2 id="settings-general">General</h2>
            <div class="settings-fields">
              <label class="field">
                <span>Project name</span>
                <input v-model.trim="form.name" required>
              </label>
              <label class="field">
                <span>Timezone</span>
                <input v-model.trim="form.timezone" placeholder="UTC" required>
              </label>
              <label class="field settings-field-wide">
                <span>Public project key</span>
                <input class="settings-code" :value="project.publicProjectKey || ''" readonly>
              </label>
            </div>
          </section>

          <section class="settings-group" aria-labelledby="settings-domains">
            <h2 id="settings-domains">Domains and URLs</h2>
            <div class="settings-fields">
              <label class="field">
                <span>Primary domain</span>
                <input v-model.trim="form.primaryDomain" placeholder="example.com" autocapitalize="none" spellcheck="false">
              </label>
              <label class="field">
                <span>Blog base path</span>
                <input v-model.trim="form.blogBasePath" placeholder="/blog" autocapitalize="none" spellcheck="false" required>
              </label>
              <label class="field settings-field-wide">
                <span>Verified domains</span>
                <textarea v-model.trim="form.verifiedDomains" class="settings-code" rows="3" autocapitalize="none" spellcheck="false" aria-describedby="settings-domains-hint" />
                <small id="settings-domains-hint">Enter one domain per line.</small>
              </label>
            </div>
          </section>

          <section class="settings-group" aria-labelledby="settings-publishing">
            <h2 id="settings-publishing">Publishing and SEO</h2>
            <div class="settings-fields">
              <label class="field">
                <span>Publisher name</span>
                <input v-model.trim="form.publisherName">
              </label>
              <label class="field">
                <span>Publisher URL</span>
                <input v-model.trim="form.publisherUrl" type="url" placeholder="https://example.com">
              </label>
              <label class="field settings-field-wide">
                <span>Default robots policy</span>
                <select v-model="form.defaultRobotsPolicy" aria-describedby="settings-robots-hint">
                  <option value="index,follow">Index pages and follow links</option>
                  <option value="noindex,nofollow">Do not index pages or follow links</option>
                  <option value="noindex,follow">Do not index pages, but follow links</option>
                </select>
                <small id="settings-robots-hint">Sets the default search engine directives for this project.</small>
              </label>
            </div>
          </section>
        </fieldset>

        <div class="settings-footer">
          <small v-if="!canManageProject">Only project owners and admins can edit these settings.</small>
          <button v-else class="button button--primary" type="submit" :disabled="mutationPending || !canSave">
            <LoaderCircle v-if="saving" class="spin" :size="16" aria-hidden="true" />
            <Save v-else :size="16" aria-hidden="true" />
            {{ saving ? 'Saving…' : 'Save settings' }}
          </button>
        </div>
      </form>

      <aside class="settings-sidebar" aria-label="Project lifecycle">
        <section class="surface settings-panel" aria-labelledby="settings-status">
          <div class="settings-panel-heading">
            <h2 id="settings-status">Project status</h2>
            <span class="status-pill" :class="statusClass(project.status)">{{ project.status }}</span>
          </div>
          <div v-if="canManageProject" class="settings-actions">
            <button class="button button--compact settings-suspend" type="button" :disabled="mutationPending || project.status === 'suspended'" @click="setStatus('suspended')">
              <PauseCircle :size="16" aria-hidden="true" />Suspend
            </button>
            <button class="button button--compact" type="button" :disabled="mutationPending || project.status === 'archived'" @click="setStatus('archived')">
              <Archive :size="16" aria-hidden="true" />Archive
            </button>
          </div>
        </section>

        <section v-if="canManageProject" class="surface settings-panel" aria-labelledby="settings-delete" :aria-busy="impactPending">
          <div class="settings-panel-heading">
            <h2 id="settings-delete">Delete project</h2>
            <button class="icon-button settings-impact-refresh" type="button" title="Refresh deletion impact" aria-label="Refresh deletion impact" :disabled="impactPending || mutationPending" @click="loadDeletionImpact">
              <RefreshCw :size="16" :class="{ spin: impactPending }" aria-hidden="true" />
            </button>
          </div>
          <p>Review affected resources before permanently deleting this project.</p>
          <p v-if="impactError" class="ui-alert ui-alert--danger" role="alert">{{ impactError }}</p>
          <p v-else-if="impactPending" role="status">Checking deletion impact…</p>
          <dl v-else-if="deletionImpact" class="settings-impact">
            <div v-for="item in impactRows" :key="item.label">
              <dt>{{ item.label }}</dt>
              <dd>{{ item.value }}</dd>
            </div>
          </dl>
          <small v-if="project.role !== 'project_owner'">Only project owners can delete this project.</small>
          <small v-else-if="deletionImpact && !deletionImpact.canDelete">Remove content and publications and clear pending jobs before deleting this project.</small>
          <button class="button settings-delete-action" type="button" :disabled="mutationPending || impactPending || !canDeleteProject" @click="deleteProject">
            <LoaderCircle v-if="deleting" class="spin" :size="16" aria-hidden="true" />
            <Trash2 v-else :size="16" aria-hidden="true" />
            Delete project
          </button>
        </section>
      </aside>
    </div>
  </div>
</template>

<script setup lang="ts">
import {
  Archive,
  LoaderCircle,
  PauseCircle,
  RefreshCw,
  Save,
  Trash2
} from 'lucide-vue-next'
import type { AdminProject, ProjectDeletionImpact } from '~/composables/useAdminApi'
import { normalizeAPIError, useAdminApi, useAdminProjectsState } from '~/composables/useAdminApi'

const route = useRoute()
const api = useAdminApi()
const projects = useAdminProjectsState()
const projectID = computed(() => {
  const value = route.params.projectId
  return Array.isArray(value) ? String(value[0] || '') : String(value || '')
})

const project = ref<AdminProject | null>(null)
const deletionImpact = ref<ProjectDeletionImpact | null>(null)
const pending = ref(true)
const saving = ref(false)
const statusPending = ref(false)
const impactPending = ref(false)
const deleting = ref(false)
const errorMessage = ref('')
const successMessage = ref('')
const impactError = ref('')

const form = reactive({
  name: '',
  primaryDomain: '',
  verifiedDomains: '',
  blogBasePath: '/blog',
  timezone: 'UTC',
  publisherName: '',
  publisherUrl: '',
  defaultRobotsPolicy: 'index,follow'
})

const canManageProject = computed(() => project.value?.role === 'project_owner' || project.value?.role === 'project_admin')
const canDeleteProject = computed(() => project.value?.role === 'project_owner' && Boolean(deletionImpact.value?.canDelete))
const canSave = computed(() => Boolean(form.name.trim() && form.blogBasePath.trim() && form.timezone.trim()))
const mutationPending = computed(() => saving.value || statusPending.value || deleting.value)
const impactRows = computed(() => {
  if (!deletionImpact.value) return []
  return [
    { label: 'Active API keys', value: deletionImpact.value.activeApiKeys },
    { label: 'Active members', value: deletionImpact.value.activeMembers },
    { label: 'Content items', value: deletionImpact.value.contentItems },
    { label: 'Published publications', value: deletionImpact.value.publishedPublications },
    { label: 'Scheduled publications', value: deletionImpact.value.scheduledPublications },
    { label: 'Redirects', value: deletionImpact.value.redirects },
    { label: 'Assets', value: deletionImpact.value.assets },
    { label: 'Webhooks', value: deletionImpact.value.webhooks },
    { label: 'Pending jobs', value: deletionImpact.value.pendingJobs }
  ]
})

onMounted(refresh)

async function refresh() {
  pending.value = true
  clearMessages()
  try {
    const response = await api.getProject(projectID.value)
    setProject(response.data)
    if (canManageProject.value) void loadDeletionImpact()
  } catch (error) {
    errorMessage.value = normalizeAPIError(error, 'Could not load project settings. Sign in again if your session has expired.')
  } finally {
    pending.value = false
  }
}

async function saveProject() {
  if (!canManageProject.value || !canSave.value || mutationPending.value) return
  saving.value = true
  clearMessages()
  try {
    const response = await api.updateProject(projectID.value, {
      ...form,
      verifiedDomains: [...new Set(form.verifiedDomains.split('\n').map(domain => domain.trim()).filter(Boolean))]
    })
    setProject(response.data)
    updateProjectSummary(response.data)
    successMessage.value = 'Project settings saved.'
  } catch (error) {
    errorMessage.value = normalizeAPIError(error, 'Could not save project settings.')
  } finally {
    saving.value = false
  }
}

async function setStatus(status: 'suspended' | 'archived') {
  const action = status === 'suspended' ? 'suspend' : 'archive'
  if (!window.confirm(`${action === 'suspend' ? 'Suspend' : 'Archive'} this project?`)) return
  statusPending.value = true
  clearMessages()
  try {
    const response = await api.projectAction(projectID.value, action)
    project.value = response.data
    updateProjectSummary(response.data)
    successMessage.value = `Project ${status}.`
  } catch (error) {
    errorMessage.value = normalizeAPIError(error, `Could not ${action} project.`)
  } finally {
    statusPending.value = false
  }
}

async function loadDeletionImpact() {
  impactPending.value = true
  impactError.value = ''
  deletionImpact.value = null
  try {
    const response = await api.projectDeletionImpact(projectID.value)
    deletionImpact.value = response.data
  } catch (error) {
    impactError.value = normalizeAPIError(error, 'Could not load deletion impact.')
  } finally {
    impactPending.value = false
  }
}

async function deleteProject() {
  if (!canDeleteProject.value || impactPending.value || mutationPending.value) return
  if (!window.confirm(`Delete ${project.value?.name || 'this project'}? This cannot be undone.`)) return
  deleting.value = true
  clearMessages()
  try {
    const id = projectID.value
    await api.deleteProject(id)
    projects.value = projects.value.filter(item => item.id !== id)
    await navigateTo('/projects')
  } catch (error) {
    errorMessage.value = normalizeAPIError(error, 'Could not delete project.')
  } finally {
    deleting.value = false
  }
}

function setProject(value: AdminProject) {
  project.value = value
  form.name = value.name || ''
  form.primaryDomain = value.primaryDomain || ''
  form.verifiedDomains = (value.verifiedDomains || []).join('\n')
  form.blogBasePath = value.blogBasePath || '/blog'
  form.timezone = value.timezone || 'UTC'
  form.publisherName = value.publisherName || ''
  form.publisherUrl = value.publisherUrl || ''
  form.defaultRobotsPolicy = value.defaultRobotsPolicy || 'index,follow'
}

function updateProjectSummary(value: AdminProject) {
  projects.value = projects.value.map(item => item.id === value.id ? value : item)
}

function statusClass(status: string) {
  switch (status) {
    case 'active':
      return 'status-pill--success'
    case 'suspended':
      return 'status-pill--warning'
    default:
      return ''
  }
}

function clearMessages() {
  errorMessage.value = ''
  successMessage.value = ''
}
</script>

<style scoped>
.settings-page {
  max-width: 72rem;
  margin-inline: auto;
  container-type: inline-size;
}

.settings-heading {
  flex-direction: row;
  align-items: center;
  gap: 12px;
}

.settings-heading button {
  flex-shrink: 0;
}

.settings-layout,
.settings-sidebar {
  display: grid;
  align-items: start;
  gap: 16px;
}

.settings-layout {
  grid-template-columns: minmax(0, 1fr);
  gap: 24px;
}

.settings-form fieldset {
  min-width: 0;
  margin: 0;
  padding: 0;
  border: 0;
}

.settings-group,
.settings-footer,
.settings-panel {
  padding: 16px;
}

.settings-group + .settings-group,
.settings-footer {
  border-top: 1px solid var(--border);
}

.settings-group h2,
.settings-panel h2 {
  margin: 0;
  font-size: 1.125rem;
  line-height: 1.75rem;
  font-weight: 600;
}

.settings-fields {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  gap: 16px;
  margin-top: 12px;
}

.settings-field-wide {
  grid-column: 1 / -1;
}

.settings-fields .field > span {
  font-size: 0.875rem;
  line-height: 1.25rem;
}

.settings-fields input,
.settings-fields textarea,
.settings-fields select {
  min-width: 0;
  font-size: 0.875rem;
  line-height: 1.25rem;
}

.settings-fields :disabled {
  opacity: 0.72;
}

.settings-fields input[readonly] {
  background: var(--surface-subtle) !important;
}

.settings-code {
  font-family: ui-monospace, monospace;
}

.settings-footer {
  display: flex;
  justify-content: flex-end;
  border-radius: 0 0 7px 7px;
  background: var(--surface-subtle);
}

.settings-panel {
  display: grid;
  gap: 12px;
}

.settings-panel-heading {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
}

.settings-panel > p,
.settings-panel > small,
.settings-form small {
  margin: 0;
  color: var(--text-soft);
  font-size: 0.875rem;
  line-height: 1.25rem;
}

.settings-panel > .ui-alert--danger {
  color: var(--danger);
}

.settings-actions {
  display: flex;
  flex-wrap: wrap;
  gap: 8px;
}

.settings-actions > button {
  flex: 1;
}

.settings-suspend:not(:disabled):hover {
  border-color: var(--amber);
  background: var(--amber-soft);
  color: var(--amber);
}

.settings-impact-refresh {
  color: var(--text-soft);
}

.settings-impact-refresh:disabled {
  opacity: 0.55;
}

.settings-impact {
  margin: 0;
  padding: 0 12px;
  border: 1px solid var(--border);
  border-radius: 6px;
  background: var(--surface-subtle);
  font-size: 0.875rem;
  line-height: 1.25rem;
}

.settings-impact > div {
  display: flex;
  justify-content: space-between;
  gap: 8px;
  padding-block: 8px;
}

.settings-impact > div + div {
  border-top: 1px solid var(--border);
}

.settings-impact dt {
  color: var(--text-soft);
}

.settings-impact dd {
  margin: 0;
  font-weight: 600;
  font-variant-numeric: tabular-nums;
}

.settings-delete-action {
  color: var(--danger);
}

.settings-delete-action:not(:disabled):hover {
  border-color: var(--danger);
  background: var(--danger-soft);
}

.settings-loading {
  display: flex;
  align-items: center;
  gap: 8px;
  padding: 24px;
  color: var(--text-soft);
}

@container (min-width: 34rem) {
  .settings-fields {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }

  .settings-group,
  .settings-footer,
  .settings-panel {
    padding: 24px;
  }
}

@container (min-width: 55rem) {
  .settings-layout {
    grid-template-columns: minmax(0, 1fr) minmax(18rem, 30%);
  }
}

@media (prefers-reduced-motion: no-preference) {
  .spin {
    animation: settings-spin 1s linear infinite;
  }
}

@keyframes settings-spin {
  to { transform: rotate(360deg); }
}
</style>
