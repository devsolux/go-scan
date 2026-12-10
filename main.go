package main

import (
	"fmt"
	"github.com/devsolux/go-scan/internal/common"
	"github.com/devsolux/go-scan/internal/plugins"
	"time"
)

func main() {
	start := time.Now()
	var Info common.HostInfo
	common.Flag(&Info)
	common.Parse(&Info)
	plugins.Scan(Info)
	fmt.Printf("[*] Scanning completed, duration: %s\n", time.Since(start))
}
