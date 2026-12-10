<template>
    <div class="logo" style="cursor: pointer" @click="goHome">
        <img :src="brandMark" alt="" />
        <span v-if="!isCollapse">磐匣KernArk</span>
    </div>
</template>

<script setup lang="ts">
import brandMark from '@/assets/images/kernark-mark.png';
import { routerToNameWithQuery } from '@/utils/router';

defineProps<{ isCollapse: boolean }>();

const goHome = () => {
    routerToNameWithQuery('home', { t: Date.now() });
};
</script>

<style scoped lang="scss">
.logo {
    display: flex;
    align-items: center;
    justify-content: center;
    height: 49px;
    z-index: 1;
    gap: 6px;
    font-size: 17px;
    font-weight: 650;
    white-space: nowrap;
    img {
        object-fit: contain;
        width: 34px;
        height: 34px;
    }
}
</style>
