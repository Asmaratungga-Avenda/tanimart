<?php

namespace App\Http\Controllers;

use App\Models\Order;
use App\Models\OrderDocumentation;
use Illuminate\Http\Request;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;
use RuntimeException;
use Throwable;

class OrderDocumentationController extends Controller
{
    private const PRIVATE_DISK = 'local';

    private const MAX_DOCUMENTATIONS_PER_ORDER = 5;

    private const MAX_FILE_SIZE_KB = 5120;

    // A 4096px square image uses about 64 MiB when decoded as RGBA.
    private const MAX_IMAGE_DIMENSION = 4096;

    private const UPLOADABLE_ORDER_STATUSES = [
        'dibayar',
        'diproses',
        'dikirim',
        'tiba',
        'selesai',
    ];

    private const ALLOWED_MIME_EXTENSIONS = [
        'image/jpeg' => 'jpg',
        'image/png' => 'png',
        'image/webp' => 'webp',
    ];

    private const FILE_FIELDS = [
        'photos',
        'photo',
        'foto',
        'fotos',
        'files',
        'file',
        'images',
        'image',
        'documents',
        'documentations',
        'documentation',
        'dokumentasi',
        'gambar',
    ];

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

    public function store(Request $request, $id)
    {
        $order = Order::find($id);

        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }

        $user = $request->user();

        if ((int) $order->customer_id !== (int) $user->id) {
            return $this->jsonResponse('gagal', 403, 'Anda bukan pemilik pesanan ini.');
        }

        if (! in_array($order->status, self::UPLOADABLE_ORDER_STATUSES, true)) {
            return $this->jsonResponse(
                'gagal',
                409,
                'Dokumentasi hanya dapat diunggah untuk pesanan yang sudah dibayar dan belum dibatalkan.'
            );
        }

        $files = $this->extractUploadedFiles($request);
        $description = $request->input('description', $request->input('deskripsi', $request->input('keterangan', $request->input('catatan'))));

        $validator = Validator::make(
            [
                'photos' => $files,
                'description' => $description,
            ],
            [
                'photos' => ['required', 'array', 'min:1', 'max:'.self::MAX_DOCUMENTATIONS_PER_ORDER],
                'photos.*' => [
                    'required',
                    'file',
                    'image',
                    'mimes:jpg,jpeg,png,webp',
                    'max:'.self::MAX_FILE_SIZE_KB,
                    'dimensions:max_width='.self::MAX_IMAGE_DIMENSION.',max_height='.self::MAX_IMAGE_DIMENSION,
                ],
                'description' => ['nullable', 'string', 'max:1000'],
            ]
        );

        if ($validator->fails()) {
            return $this->jsonResponse('gagal', 422, 'Validasi gagal', null, $validator->errors());
        }

        $normalizedDescription = is_string($description) && trim($description) !== ''
            ? trim($description)
            : null;

        $preparedFiles = [];

        foreach ($files as $file) {
            $mimeType = $file->getMimeType();
            $extension = self::ALLOWED_MIME_EXTENSIONS[$mimeType] ?? null;

            if ($extension === null) {
                return $this->jsonResponse(
                    'gagal',
                    422,
                    'Validasi gagal',
                    null,
                    ['photos' => ['Format foto dokumentasi tidak didukung.']]
                );
            }

            $preparedFiles[] = [
                'file' => $file,
                'mime_type' => $mimeType,
                'extension' => $extension,
            ];
        }

        $diskName = self::PRIVATE_DISK;
        $disk = Storage::disk($diskName);
        $storedPaths = [];
        $result = null;

        try {
            $result = DB::transaction(function () use ($id, $user, $preparedFiles, $normalizedDescription, $diskName, $disk, &$storedPaths) {
                $lockedOrder = Order::lockForUpdate()->find($id);

                if (! $lockedOrder) {
                    return ['error' => 'not_found'];
                }

                if (! in_array($lockedOrder->status, self::UPLOADABLE_ORDER_STATUSES, true)) {
                    return ['error' => 'status_not_uploadable'];
                }

                $existingCount = OrderDocumentation::where('order_id', $lockedOrder->id)->count();

                if ($existingCount + count($preparedFiles) > self::MAX_DOCUMENTATIONS_PER_ORDER) {
                    return ['error' => 'limit'];
                }

                $created = [];

                foreach ($preparedFiles as $prepared) {
                    $file = $prepared['file'];
                    $mimeType = $prepared['mime_type'];
                    $extension = $prepared['extension'];
                    $filename = Str::uuid()->toString().'.'.$extension;
                    $directory = 'order-documentations/'.$lockedOrder->id;
                    $path = $disk->putFileAs($directory, $file, $filename);

                    if (! is_string($path) || $path === '') {
                        throw new RuntimeException('Foto dokumentasi gagal disimpan.');
                    }

                    $storedPaths[] = $path;

                    $created[] = OrderDocumentation::create([
                        'order_id' => $lockedOrder->id,
                        'user_id' => $user->id,
                        'disk' => $diskName,
                        'path' => $path,
                        'original_filename' => $this->sanitizeOriginalFilename($file->getClientOriginalName(), $extension),
                        'mime_type' => $mimeType,
                        'file_size' => (int) $file->getSize(),
                        'description' => $normalizedDescription,
                    ]);
                }

                return ['documentations' => $created];
            });
        } catch (Throwable $e) {
            $this->deleteStoredFiles($diskName, $storedPaths);
            report($e);

            return $this->jsonResponse('gagal', 500, 'Dokumentasi pesanan gagal disimpan.');
        }

        if (($result['error'] ?? null) === 'not_found') {
            $this->deleteStoredFiles($diskName, $storedPaths);

            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }

        if (($result['error'] ?? null) === 'status_not_uploadable') {
            $this->deleteStoredFiles($diskName, $storedPaths);

            return $this->jsonResponse(
                'gagal',
                409,
                'Dokumentasi hanya dapat diunggah untuk pesanan yang sudah dibayar dan belum dibatalkan.'
            );
        }

        if (($result['error'] ?? null) === 'limit') {
            $this->deleteStoredFiles($diskName, $storedPaths);

            return $this->jsonResponse(
                'gagal',
                422,
                'Maksimal '.self::MAX_DOCUMENTATIONS_PER_ORDER.' foto dokumentasi per pesanan.',
                null,
                ['photos' => ['Maksimal '.self::MAX_DOCUMENTATIONS_PER_ORDER.' foto dokumentasi per pesanan.']]
            );
        }

        $documentations = $result['documentations'] ?? [];

        return $this->jsonResponse(
            'sukses',
            201,
            'Dokumentasi pesanan berhasil diunggah',
            [
                'id' => $documentations[0]->id ?? null,
                'documentation' => $documentations[0] ?? null,
                'documentations' => $documentations,
            ]
        );
    }

    public function index(Request $request, $id)
    {
        $order = Order::find($id);

        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }

        if (! $this->canViewOrderDocumentation($request->user(), $order)) {
            return $this->jsonResponse('gagal', 403, 'Anda bukan pemilik pesanan ini.');
        }

        $documentations = OrderDocumentation::where('order_id', $order->id)
            ->orderBy('id')
            ->get();

        return $this->jsonResponse(
            'sukses',
            200,
            'Dokumentasi pesanan berhasil diambil',
            $documentations,
            null,
            ['total' => $documentations->count()]
        );
    }

    public function file(Request $request, $id, $documentation)
    {
        $order = Order::find($id);

        if (! $order) {
            return $this->jsonResponse('gagal', 404, 'Pesanan tidak ditemukan');
        }

        if (! $this->canViewOrderDocumentation($request->user(), $order)) {
            return $this->jsonResponse('gagal', 403, 'Anda bukan pemilik pesanan ini.');
        }

        $documentation = OrderDocumentation::where('order_id', $order->id)
            ->whereKey($documentation)
            ->first();

        if (! $documentation) {
            return $this->jsonResponse('gagal', 404, 'Dokumentasi tidak ditemukan');
        }

        try {
            $disk = Storage::disk($documentation->disk ?: self::PRIVATE_DISK);

            if (! $disk->exists($documentation->path)) {
                return $this->jsonResponse('gagal', 404, 'File dokumentasi tidak ditemukan');
            }

            return $disk->response($documentation->path, $documentation->original_filename, [
                'Content-Type' => $documentation->mime_type,
                'Cache-Control' => 'private, no-store, max-age=0',
                'X-Content-Type-Options' => 'nosniff',
            ]);
        } catch (Throwable $e) {
            report($e);

            return $this->jsonResponse('gagal', 404, 'File dokumentasi tidak ditemukan');
        }
    }

    private function canViewOrderDocumentation($user, Order $order): bool
    {
        if (! $user) {
            return false;
        }

        return $user->isAdmin() || (int) $order->customer_id === (int) $user->id;
    }

    private function extractUploadedFiles(Request $request): array
    {
        $files = [];

        foreach (self::FILE_FIELDS as $field) {
            $value = $request->file($field);

            if ($value instanceof UploadedFile) {
                $files[] = $value;

                continue;
            }

            if (is_array($value)) {
                foreach ($value as $file) {
                    if ($file instanceof UploadedFile) {
                        $files[] = $file;
                    }
                }
            }
        }

        return $files;
    }

    private function sanitizeOriginalFilename(string $originalName, string $fallbackExtension): string
    {
        $name = str_replace(["\0", '\\'], ['', '/'], $originalName);
        $name = trim(basename($name));

        if ($name === '' || $name === '.' || $name === '..') {
            return 'dokumentasi.'.$fallbackExtension;
        }

        return Str::limit($name, 255, '');
    }

    private function deleteStoredFiles(string $diskName, array $paths): void
    {
        if ($paths === []) {
            return;
        }

        try {
            $disk = Storage::disk($diskName);

            foreach ($paths as $path) {
                if ($disk->exists($path)) {
                    $disk->delete($path);
                }
            }
        } catch (Throwable $e) {
            report($e);
        }
    }
}
