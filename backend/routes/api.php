<?php

use App\Http\Controllers\AdminController;
use App\Http\Controllers\RecoveryController;
use App\Http\Controllers\SyncController;
use App\Http\Middleware\RequireAdmin;
use Illuminate\Support\Facades\Route;

Route::middleware('throttle:60,1,sync')->group(function (): void {
    Route::post('sync/push', [SyncController::class, 'push']);
    Route::post('sync/status', [SyncController::class, 'statuses']);
    Route::get('sync/pull', [SyncController::class, 'pull']);
    Route::post('reports/{id}/photos', [SyncController::class, 'photo'])->whereUuid('id');
    Route::delete('reports/{id}', [SyncController::class, 'delete'])->whereUuid('id');
    Route::get('photos/{id}', [SyncController::class, 'showPhoto'])->whereUuid('id')->name('photos.show');
    Route::get('recovery/{id}/{phase}', [RecoveryController::class, 'photo'])->whereUuid('id');
});

Route::post('admin/login', [AdminController::class, 'login'])->middleware('throttle:5,1,login');
Route::middleware([RequireAdmin::class, 'throttle:120,1,admin'])->prefix('admin')->group(function (): void {
    Route::post('logout', [AdminController::class, 'logout']);
    Route::get('reports', [AdminController::class, 'reports']);
    Route::post('reports/{id}/verify', [AdminController::class, 'verify'])->whereUuid('id');
    Route::get('photos/{id}', [SyncController::class, 'showAdminPhoto'])->whereUuid('id');
    Route::post('reports/{id}/activities', [RecoveryController::class, 'store'])->whereUuid('id');
    Route::post('reports/{id}/recovered', [RecoveryController::class, 'recovered'])->whereUuid('id');
    Route::get('recovery/{id}/{phase}', [RecoveryController::class, 'photo'])->whereUuid('id');
});
