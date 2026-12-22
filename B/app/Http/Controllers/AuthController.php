<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;
use Laravel\Sanctum\PersonalAccessToken;

class AuthController extends Controller
{
    public function register(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'name' => 'required|string|max:255',
            'email' => 'required|email|max:255|unique:users,email',
            'password' => 'required|string|min:8|confirmed',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'status' => 'gagal',
                'code' => '422',
                'message' => 'Validasi gagal',
                'errors' => $validator->errors(),
            ], 422);
        }

        $user = User::create([
            ...$validator->validated(),
            'role' => 'customer',
        ]);

        return $this->tokenResponse($user, 201);
    }

    public function login(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'email' => 'required|email',
            'password' => 'required|string',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'status' => 'gagal',
                'code' => '422',
                'message' => 'Validasi gagal',
                'errors' => $validator->errors(),
            ], 422);
        }

        $user = User::where('email', $validator->validated()['email'])->first();

        if (! $user || ! Hash::check($validator->validated()['password'], $user->password)) {
            return response()->json([
                'status' => 'gagal',
                'code' => '401',
                'message' => 'Email atau kata sandi tidak valid.',
            ], 401);
        }

        return $this->tokenResponse($user);
    }

    public function google(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'id_token' => ['required', 'string'],
        ]);

        if ($validator->fails()) {
            return response()->json([
                'status' => 'gagal',
                'code' => '422',
                'message' => 'Token Google wajib diisi.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $clientId = config('services.google.client_id');
        if (! is_string($clientId) || trim($clientId) === '') {
            return response()->json([
                'status' => 'gagal',
                'code' => '503',
                'message' => 'Login Google belum dikonfigurasi pada server.',
            ], 503);
        }

        try {
            $response = Http::timeout(10)->get('https://oauth2.googleapis.com/tokeninfo', [
                'id_token' => $validator->validated()['id_token'],
            ]);
        } catch (ConnectionException) {
            return response()->json([
                'status' => 'gagal',
                'code' => '503',
                'message' => 'Tidak dapat menghubungi layanan Google. Silakan coba lagi.',
            ], 503);
        }

        if (! $response->ok()) {
            return response()->json([
                'status' => 'gagal',
                'code' => '401',
                'message' => 'Token Google tidak valid atau sudah kedaluwarsa.',
            ], 401);
        }

        $payload = $response->json();
        if (! is_array($payload)) {
            return response()->json([
                'status' => 'gagal',
                'code' => '401',
                'message' => 'Respons verifikasi Google tidak valid.',
            ], 401);
        }

        $aud = (string) ($payload['aud'] ?? '');
        $iss = (string) ($payload['iss'] ?? '');
        $sub = trim((string) ($payload['sub'] ?? ''));
        $rawExp = $payload['exp'] ?? null;
        $exp = is_numeric($rawExp) ? (int) $rawExp : 0;
        $email = strtolower(trim((string) ($payload['email'] ?? '')));
        $emailVerified = filter_var($payload['email_verified'] ?? false, FILTER_VALIDATE_BOOLEAN);

        $validIssuers = ['https://accounts.google.com', 'accounts.google.com'];
        $notExpired = $exp > 0 && $exp > time();

        if (
            ! hash_equals(trim($clientId), $aud)
            || ! in_array($iss, $validIssuers, true)
            || ! $notExpired
            || $sub === ''
            || $email === ''
            || ! $emailVerified
        ) {
            return response()->json([
                'status' => 'gagal',
                'code' => '401',
                'message' => 'Akun Google tidak terverifikasi untuk aplikasi ini.',
            ], 401);
        }

        $user = User::query()->firstOrCreate(
            ['email' => $email],
            [
                'name' => trim((string) ($payload['name'] ?? '')) ?: Str::before($email, '@'),
                'password' => Hash::make(Str::random(32)),
                'role' => 'customer',
                'email_verified_at' => now(),
            ],
        );

        return $this->tokenResponse($user);
    }

    public function me(Request $request)
    {
        return response()->json([
            'status' => 'sukses',
            'code' => '200',
            'message' => 'Data pelanggan berhasil diambil.',
            'data' => ['user' => $request->user()],
        ]);
    }

    public function logout(Request $request)
    {
        $token = $request->user()->currentAccessToken();
        if ($token instanceof PersonalAccessToken) {
            $token->delete();
        }

        return response()->json([
            'status' => 'sukses',
            'code' => '200',
            'message' => 'Anda berhasil keluar.',
        ]);
    }

    private function tokenResponse(User $user, int $status = 200)
    {
        $token = $user->createToken(
            'flutter-customer',
            ['customer'],
            now()->addDays(30),
        )->plainTextToken;

        return response()->json([
            'status' => 'sukses',
            'code' => (string) $status,
            'message' => 'Autentikasi berhasil.',
            'data' => [
                'token' => $token,
                'user' => $user,
            ],
        ], $status);
    }
}
