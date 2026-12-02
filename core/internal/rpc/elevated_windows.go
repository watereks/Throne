package rpc

import "ThronicCore/internal/elevation"

func isElevated() bool {
	return elevation.Elevated()
}
