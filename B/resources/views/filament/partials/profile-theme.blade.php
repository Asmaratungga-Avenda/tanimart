@props([
    'value' => null,
])
@php
    use Filament\Support\Icons\Heroicon;
@endphp

<div x-data="{}" class="fi-theme-switcher" role="group" aria-label="Pilih mode tampilan">
    <x-filament-panels::theme-switcher.button
        :icon="Heroicon::Sun"
        theme="light"
        x-on:click="setTheme('light')"
    />

    <x-filament-panels::theme-switcher.button
        :icon="Heroicon::Moon"
        theme="dark"
        x-on:click="setTheme('dark')"
    />

    <x-filament-panels::theme-switcher.button
        :icon="Heroicon::ComputerDesktop"
        theme="system"
        x-on:click="setTheme('system')"
    />
</div>

<script>
    function themeInit() {
        // Alpine inisialisasi sudah dilakukan oleh Filament di alpine:init;
        // kita hanya perlu set variable tema dari localStorage.
        const stored = localStorage.getItem('filament:theme:mode');
        if (stored) {
            window.Alpine.store('theme', stored);
        }
    }

    function setTheme(theme) {
        localStorage.setItem('filament:theme:mode', theme);
        window.Alpine.store('theme', theme);
        const event = new CustomEvent('theme-changed', { detail: theme });
        window.dispatchEvent(event);
    }

    // Inisialisasi saat halaman dimuat
    document.addEventListener('alpine:init', () => {
        themeInit();
    });
</script>