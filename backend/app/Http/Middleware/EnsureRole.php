<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** role:trainer or role:member in a route's middleware. */
class EnsureRole
{
    public function handle(Request $request, Closure $next, string $role): Response
    {
        abort_unless($request->user()?->role->value === $role, 403, $role === 'trainer'
            ? 'That part of the app is for trainers.'
            : 'Trainer accounts can\'t connect to a trainer.');

        return $next($request);
    }
}
