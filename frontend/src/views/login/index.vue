<template>
    <div class="flex items-center justify-center min-h-screen relative bg-gray-100">
        <div class="absolute inset-0 bg-cover bg-center bg-no-repeat" :style="backgroundStyle"></div>
        <div
            v-if="externalLoginPending"
            v-loading="true"
            class="absolute inset-0 z-20 bg-gray-100"
            aria-busy="true"
        ></div>
        <div
            v-show="!externalLoginPending"
            :style="{ opacity: backgroundOpacity, width: containerWidth, height: containerHeight }"
            class="bg-white shadow-lg relative z-10 border border-gray-200 flex overflow-hidden"
            id="login-container"
        >
            <div class="grid items-stretch w-full" :style="loginGridStyle">
                <div
                    v-if="showLogo"
                    class="relative flex justify-center overflow-hidden"
                    :style="{ height: containerHeight }"
                >
                    <div class="flex flex-col items-center justify-center px-8 text-center">
                        <img :src="brandMark" alt="" class="h-40 w-40 object-contain" />
                        <p class="text-3xl font-semibold text-[var(--el-text-color-primary)]">磐匣KernArk</p>
                        <p class="mt-2 text-sm text-[var(--el-text-color-secondary)]">北京月明潮生科技有限公司开发</p>
                    </div>
                </div>
                <div :class="loginFormClass">
                    <p v-if="!showLogo" class="mb-3 text-center text-xl font-semibold">磐匣KernArk</p>
                    <LoginForm
                        ref="loginRef"
                        @external-login-ready="externalLoginPending = false"
                        @theme-ready="loadBackground"
                    ></LoginForm>
                </div>
            </div>
        </div>
    </div>
</template>

<script setup lang="ts">
import LoginForm from './components/login-form.vue';
import { ref, onMounted } from 'vue';
import brandMark from '@/assets/images/kernark-mark.png';
import { useGlobalStore } from '@/composables/useGlobalStore';
import { hasExternalLoginTicket } from '@/utils/external-login';
defineOptions({ name: 'Login' });
const { entrance, themeConfig } = useGlobalStore();
const backgroundOpacity = ref(1);
const defaultLoginBgImage = new URL('@/assets/images/1panel-login-bg.jpg', import.meta.url).href;
const backgroundStyle = ref<{ backgroundImage?: string; backgroundColor?: string }>({});
const externalLoginPending = ref(hasExternalLoginTicket());

const mySafetyCode = defineProps({
    code: {
        type: String,
        default: '',
    },
});

const getStatus = async () => {
    let code = mySafetyCode.code;
    if (code != '') {
        entrance.value = code;
    }
};

const loadBackground = () => {
    const { loginBackground, loginBgType } = themeConfig.value;
    if (loginBgType === 'color') {
        backgroundStyle.value = {
            backgroundColor: loginBackground,
        };
        return;
    }
    let url = defaultLoginBgImage;
    if (loginBgType === 'image' && loginBackground) {
        url =
            loginBackground === 'loginBackground' ? `/api/v2/images/loginBackground?t=${Date.now()}` : loginBackground;
    }
    const img = new Image();
    img.onload = () => {
        backgroundStyle.value = {
            backgroundImage: `url(${url})`,
        };
    };
    img.onerror = () => {
        backgroundStyle.value = {
            backgroundImage: `url(${defaultLoginBgImage})`,
        };
    };
    img.src = url;
};

onMounted(getStatus);

const FIXED_WIDTH = 1000;
const FIXED_HEIGHT = 415;
const useWindowSize = () => {
    const width = ref(window.innerWidth);
    const height = ref(window.innerHeight);

    const updateSize = () => {
        width.value = window.innerWidth;
        height.value = window.innerHeight;
    };

    onMounted(() => window.addEventListener('resize', updateSize));
    onUnmounted(() => window.removeEventListener('resize', updateSize));

    return { width, height };
};
const { width } = useWindowSize();
const showLogo = computed(() => width.value >= FIXED_WIDTH);
const containerWidth = computed(() => `${FIXED_WIDTH}px`);
const containerHeight = computed(() => `${FIXED_HEIGHT}px`);
const loginGridStyle = computed(() => ({
    gridTemplateColumns: showLogo.value ? 'repeat(2, minmax(0, 1fr))' : 'minmax(0, 1fr)',
}));
const loginFormClass = computed(() => {
    return showLogo.value
        ? 'flex items-center justify-center p-4 min-w-0'
        : 'flex flex-col items-center justify-center p-4 w-full min-w-0';
});
</script>
