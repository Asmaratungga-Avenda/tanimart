@extends('filament::layouts.app')

@section('content')
<div class="flex flex-col sm:flex-row gap-4">
    <div class="w-full sm:w-1/2">
        {{ $form->component('avatar') }}
    </div>
    <div class="w-full sm:w-1/2">
        {{ $form->component('name') }}
    </div>
</div>

<div class="my-4">
    {{ $form->component('username') }}
</div>

<div>
    {{ $form->component('bio') }}
</div>

<div class="my-4">
    {{-- Email readonly --}}
    <x-input:text :name="old('email')" :value="$user->email" disabled />
</div>

<div>
    {{ $form->component('phone') }}
</div>

<div>
    {{ $form->component('gender') }}
</div>

<div class="mt-6">
    <x-filament-panels::button :type="submit" :label="__('Simpan Perubahan')" class="btn btn-primary" />
</div>
@endsection