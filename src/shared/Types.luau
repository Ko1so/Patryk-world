--!strict

export type ServiceLifecycle = {
	Init: (() -> ())?,
	Start: (() -> ())?,
}

export type PlayerSession = {
	UserId: number,
	JoinedAt: number,
	LastActionAt: number,
}

export type ActionRequest = {
	ActionId: string,
	Timestamp: number,
}

export type ActionResult = {
	Ok: boolean,
	Reason: string?,
}

return {}
