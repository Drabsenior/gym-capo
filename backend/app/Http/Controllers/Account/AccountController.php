<?php

namespace App\Http\Controllers\Account;

use App\Account\AccountEraser;
use App\Account\AccountExport;
use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

/**
 * @group Account
 *
 * Your data, all of it: take a copy, or delete it for good.
 */
class AccountController extends Controller
{
    /**
     * Export everything
     *
     * A zip with one JSON file per kind of data and the body photos as
     * plain JPEGs.
     *
     * @response 200 scenario="A zip file" binary
     */
    public function export(Request $request, AccountExport $export): BinaryFileResponse
    {
        $user = $request->user();
        $name = 'gym-capo-'.now()->setTimezone($user->timezone)->toDateString().'.zip';

        return response()->download($export->build($user), $name, ['Content-Type' => 'application/zip'])
            ->deleteFileAfterSend();
    }

    /**
     * Delete my account
     *
     * Deletes the account and everything in it, now and for good: workouts,
     * trackers, food, photos, chats (the trainer's copy too). Needs the PIN,
     * so a phone left unlocked can't do it.
     *
     * @bodyParam pin string required The account's 6-digit PIN. Example: 258036
     */
    public function destroy(Request $request, AccountEraser $eraser): Response
    {
        $data = $request->validate(['pin' => ['required', 'string']]);
        $user = $request->user();

        if (! Hash::check($data['pin'], $user->pin)) {
            throw ValidationException::withMessages(['pin' => 'That PIN isn\'t right, so nothing was deleted.']);
        }

        $eraser->erase($user);

        return response()->noContent();
    }
}
