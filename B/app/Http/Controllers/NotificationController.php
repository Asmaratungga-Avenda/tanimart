<?php

namespace App\Http\Controllers;

use App\Models\AppNotification;
use Illuminate\Http\Request;

class NotificationController extends Controller
{
    private function jsonResponse($status, $code, $message, $data = null, $errors = null, $meta = null, ?int $unreadCount = null)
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

        if ($unreadCount !== null) {
            $response['unread_count'] = $unreadCount;
        }

        return response()->json($response, (int) $code);
    }

    public function index(Request $request)
    {
        $userId = (int) $request->user()->id;
        $page = max(1, (int) $request->query('page', 1));
        $perPage = min(50, max(1, (int) $request->query('per_page', 20)));

        $query = AppNotification::where('user_id', $userId)
            ->orderByDesc('created_at')
            ->orderByDesc('id');

        $total = (clone $query)->count();
        $notifications = $query->forPage($page, $perPage)
            ->get()
            ->map(fn (AppNotification $notification): array => $notification->toApiArray())
            ->values()
            ->all();

        $unreadCount = AppNotification::where('user_id', $userId)
            ->where('is_read', false)
            ->count();

        return $this->jsonResponse(
            'sukses',
            200,
            'Daftar notifikasi berhasil diambil',
            $notifications,
            null,
            [
                'current_page' => $page,
                'per_page' => $perPage,
                'total' => $total,
            ],
            $unreadCount,
        );
    }

    public function markRead(Request $request, $id)
    {
        $userId = (int) $request->user()->id;

        $notification = AppNotification::where('user_id', $userId)->find($id);
        if (! $notification) {
            return $this->jsonResponse('gagal', 404, 'Notifikasi tidak ditemukan');
        }

        if (! $notification->is_read) {
            $notification->is_read = true;
            $notification->save();
        }

        return $this->jsonResponse(
            'sukses',
            200,
            'Notifikasi ditandai sudah dibaca',
            $notification->toApiArray(),
        );
    }

    public function markAllRead(Request $request)
    {
        $userId = (int) $request->user()->id;

        $updated = AppNotification::where('user_id', $userId)
            ->where('is_read', false)
            ->update(['is_read' => true]);

        return $this->jsonResponse(
            'sukses',
            200,
            'Semua notifikasi ditandai sudah dibaca',
            ['updated_count' => $updated],
            null,
            null,
            0,
        );
    }
}
