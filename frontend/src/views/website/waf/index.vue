<template>
    <LayoutContent :title="$t('basicWaf.title')" :divider="true">
        <template #main>
            <el-form v-loading="loading" label-position="top" class="w-full max-w-3xl">
                <el-form-item :label="$t('basicWaf.scope')">
                    <el-select v-model="selection" :disabled="loading || saving" @change="load">
                        <el-option :label="$t('basicWaf.global')" value="global" />
                        <el-option
                            v-for="site in sites"
                            :key="site.id"
                            :label="site.primaryDomain || site.alias"
                            :value="'site:' + site.id"
                        />
                        <el-option v-for="list in lists" :key="list" :label="label(list)" :value="list" />
                    </el-select>
                </el-form-item>
                <el-alert v-if="unavailable" type="info" :closable="false" :title="$t('basicWaf.unavailable')" />
                <template v-else-if="config">
                    <el-form-item v-if="isList" :label="$t('basicWaf.ruleJSON')">
                        <el-input v-model="ruleJSON" type="textarea" :rows="8" spellcheck="false" />
                    </el-form-item>
                    <div v-else class="grid grid-cols-1 gap-x-6 sm:grid-cols-2">
                        <el-form-item v-for="key in Object.keys(config.switches || {})" :key="key" :label="label(key)">
                            <el-switch v-if="config.switches" v-model="config.switches[key]" />
                        </el-form-item>
                    </div>
                    <el-button type="primary" v-permission :loading="saving" @click="save">
                        {{ $t('commons.button.save') }}
                    </el-button>
                </template>
            </el-form>
        </template>
    </LayoutContent>
</template>

<script setup lang="ts">
import http from '@/api';
import { listWebsites } from '@/api/modules/website';
import type { Website } from '@/api/interface/website';
import { MsgError, MsgSuccess } from '@/utils/message';
import { computed, onMounted, ref } from 'vue';
import { useI18n } from 'vue-i18n';

type BasicWAFConfig = { switches?: Record<string, boolean>; rules?: unknown[] };

const { t } = useI18n();
const lists = ['ipBlack', 'ipWhite', 'urlBlack', 'urlWhite', 'uaBlack', 'uaWhite'];
const sites = ref<Website.WebsiteDTO[]>([]);
const config = ref<BasicWAFConfig>();
const selection = ref('global');
const ruleJSON = ref('');
const loading = ref(false);
const saving = ref(false);
const unavailable = ref(false);
const isList = computed(() => lists.includes(selection.value));
const websiteID = computed(() => (selection.value.startsWith('site:') ? Number(selection.value.slice(5)) : 0));
const label = (key: string) => t('basicWaf.rules.' + key);

const load = async () => {
    loading.value = true;
    unavailable.value = false;
    config.value = undefined;
    try {
        const response = await http.get<BasicWAFConfig>(
            '/websites/waf/basic',
            { websiteID: websiteID.value, list: isList.value ? selection.value : '' },
            { skipErrorMessage: true },
        );
        config.value = response.data;
        ruleJSON.value = JSON.stringify(response.data.rules ?? [], null, 2);
    } catch {
        unavailable.value = true;
    } finally {
        loading.value = false;
    }
};

const save = async () => {
    let rules: unknown[] = [];
    if (isList.value) {
        try {
            rules = JSON.parse(ruleJSON.value);
            if (!Array.isArray(rules)) throw new Error('WAF rules must be an array');
        } catch {
            MsgError(t('basicWaf.invalidJSON'));
            return;
        }
    }
    saving.value = true;
    try {
        await http.post('/websites/waf/basic', {
            websiteID: websiteID.value,
            list: isList.value ? selection.value : '',
            ...(isList.value ? { rules } : { switches: config.value?.switches }),
        });
        MsgSuccess(t('commons.msg.operationSuccess'));
    } finally {
        saving.value = false;
    }
};

onMounted(async () => {
    await load();
    try {
        const response = await listWebsites();
        sites.value = (response.data ?? []).filter((site) => site.type !== 'stream');
    } catch {
        sites.value = [];
    }
});
</script>
