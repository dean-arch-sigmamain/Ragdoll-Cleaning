-- Tuning for the physical gameplay: slipping, ragdoll hits, holding and throwing trash, parties.
-- The server reads every value here; clients only use them for feel (hold distance, charge bar).
return {
	Slip = {
		Chance = 0.5, -- per new step onto a puddle, not per frame
		MinSpeed = 6, -- studs/s: standing still on a puddle never slips
		RagdollTime = 2.2,
		Push = 20, -- forward slide along the walking direction (studs/s)
		SideJitter = 6, -- random sideways wobble (studs/s)
		Lift = 7, -- small hop so the feet leave the floor
		PlayerCooldown = 3, -- seconds after getting back up before the next slip roll
		PuddleCooldown = 4, -- seconds before the same puddle can roll again for the same player
	},
	Hits = {
		FurnitureSpeed = 20, FurnitureRagdoll = 2.5, -- a shoved piece flying into you
		TrashSpeed = 40, TrashRagdoll = 1.4, -- a hard throw to the head
		FallTime = 1.1, FallRagdoll = 2.5,
		OofGap = 1, -- seconds between two OOFs of the same janitor
	},
	Trash = {
		GrabRange = 11, -- studs from the head
		HoldDistance = 4.5, -- in front of the camera
		MaxHoldDistance = 16, -- dropped automatically when it gets stuck further away
		ReGrabDelay = 0.6, -- thrown trash can be caught again after this
		GrabCooldown = 0.25,
	},
	Throw = {
		CameraThrow = true, -- tap: throw where the camera looks at CameraSpeed
		ChargeThrow = true, -- hold: charge between ChargeMinSpeed and ChargeMaxSpeed
		TapTime = 0.18, -- shorter presses count as a tap
		CameraSpeed = 55,
		ChargeMinSpeed = 35,
		ChargeMaxSpeed = 95,
		ChargeTime = 1.2, -- seconds to full power
		MaxSpeed = 100, -- hard cap checked on the server
		Lift = 8, -- extra upward speed at full power for a nice arc
		Cooldown = 0.45,
	},
	Party = {
		MaxPlayers = 4,
	},
}
