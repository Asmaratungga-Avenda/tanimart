<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;
use Throwable;

class ProfileController extends Controller
{
    private function jsonResponse($status, $code, $message, $data = null, $errors = null, $meta = null)
    {
        $response = [
            'success' => $status === 'sukses',
            'status' => $status,
            'code' => (string) $code,
            'message' => $message,
            'data' => $data,
            'meta' => $meta,
        ];

        if ($errors !== null) {
            $response['errors'] = $errors;
        }

        return response()->json($response, (int) $code);
    }

    public function updateAvatar(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'avatar' => [
                'required',
                'image',
                'mimes:jpg,jpeg,png,webp',
                'max:5120',
                'dimensions:max_width=4096,max_height=4096',
            ],
        ]);

        if ($validator->fails()) {
            return $this->jsonResponse(
                'gagal',
                422,
                'Validasi gagal',
                null,
                $validator->errors()
            );
        }

        $user = $request->user();
        $file = $request->file('avatar');

        $extensionMap = [
            'image/jpeg' => 'jpg',
            'image/png' => 'png',
            'image/webp' => 'webp',
        ];

        $extension = $extensionMap[$file->getMimeType()] ?? null;

        if ($extension === null) {
            return $this->jsonResponse(
                'gagal',
                422,
                'Validasi gagal',
                null,
                ['avatar' => ['Format foto tidak didukung.']]
            );
        }

        $directory = 'avatars/'.$user->id;
        $filename = Str::uuid()->toString().'.'.$extension;
        $disk = Storage::disk('public');

        try {
            $newPath = $disk->putFileAs($directory, $file, $filename, ['visibility' => 'public']);
        } catch (Throwable $e) {
            report($e);

            return $this->jsonResponse(
                'gagal',
                500,
                'Foto profil gagal disimpan.'
            );
        }

        if (! is_string($newPath) || $newPath === '') {
            return $this->jsonResponse(
                'gagal',
                500,
                'Foto profil gagal disimpan.'
            );
        }

        $oldPath = $user->avatar;
        $saved = false;

        try {
            $saved = $user->update(['avatar' => $newPath]);
        } catch (Throwable $e) {
            report($e);
        }

        if (! $saved) {
            try {
                $disk->delete($newPath);
            } catch (Throwable $e) {
                report($e);
            }

            return $this->jsonResponse(
                'gagal',
                500,
                'Foto profil gagal disimpan.'
            );
        }

        if (
            $oldPath &&
            $oldPath !== $newPath &&
            $this->isOwnedAvatarPath($oldPath, (int) $user->id)
        ) {
            try {
                if ($disk->exists($oldPath)) {
                    $disk->delete($oldPath);
                }
            } catch (Throwable $e) {
                report($e);
            }
        }

        $user->refresh();

        return $this->jsonResponse(
            'sukses',
            200,
            'Foto profil berhasil diperbarui',
            ['user' => $user]
        );
    }

    public function destroyAvatar(Request $request)
    {
        $user = $request->user();
        $oldPath = $user->avatar;

        if (! $oldPath) {
            $user->refresh();

            return $this->jsonResponse(
                'sukses',
                200,
                'Foto profil berhasil dihapus',
                ['user' => $user]
            );
        }

        $saved = false;

        try {
            $saved = $user->update(['avatar' => null]);
        } catch (Throwable $e) {
            report($e);
        }

        if (! $saved) {
            return $this->jsonResponse(
                'gagal',
                500,
                'Foto profil gagal dihapus.'
            );
        }

        if ($this->isOwnedAvatarPath($oldPath, (int) $user->id)) {
            try {
                $disk = Storage::disk('public');

                if ($disk->exists($oldPath)) {
                    $disk->delete($oldPath);
                }
            } catch (Throwable $e) {
                report($e);
            }
        }

        $user->refresh();

        return $this->jsonResponse(
            'sukses',
            200,
            'Foto profil berhasil dihapus',
            ['user' => $user]
        );
    }

    private function isOwnedAvatarPath(?string $path, int $userId): bool
    {
        if (! is_string($path) || $path === '') {
            return false;
        }

        if (str_contains($path, '\\') || str_contains($path, "\0")) {
            return false;
        }

        $segments = explode('/', $path);

        if (count($segments) < 3) {
            return false;
        }

        if ($segments[0] !== 'avatars' || $segments[1] !== (string) $userId) {
            return false;
        }

        foreach ($segments as $segment) {
            if ($segment === '' || $segment === '.' || $segment === '..') {
                return false;
            }
        }

        return true;
    }
}
