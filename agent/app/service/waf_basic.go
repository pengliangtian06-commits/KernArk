package service

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"sync"

	"github.com/1Panel-dev/1Panel/agent/app/repo"
	"github.com/1Panel-dev/1Panel/agent/constant"
)

var basicWAFMu sync.Mutex

var basicWAFSwitches = []string{
	"waf", "args", "cookie", "header", "defaultUaBlack", "defaultUrlBlack",
	"methodWhite", "sql", "xss", "cc", "fileExt", "strict", "notFoundCount", "attackCount",
}

var basicWAFLists = []string{"ipWhite", "ipBlack", "urlWhite", "urlBlack", "uaWhite", "uaBlack"}

type BasicWAFConfig struct {
	Switches map[string]bool `json:"switches,omitempty"`
	Rules    json.RawMessage `json:"rules,omitempty"`
}

// Manage only community settings on the official OpenResty app. Other keys stay intact.
func BasicWAF(websiteID uint, list string, update *BasicWAFConfig) (BasicWAFConfig, error) {
	basicWAFMu.Lock()
	defer basicWAFMu.Unlock()
	var result BasicWAFConfig
	if list != "" && (websiteID != 0 || !slices.Contains(basicWAFLists, list)) {
		return result, errors.New("unsupported WAF rule list")
	}
	install, err := getAppInstallByKey(constant.AppOpenresty)
	if err != nil {
		return result, err
	}
	name := filepath.Join("conf", "global.json")
	if list != "" {
		name = filepath.Join("rules", list+".json")
	} else if websiteID != 0 {
		site, err := websiteRepo.GetFirst(repo.WithByID(websiteID))
		if err != nil {
			return result, err
		}
		if site.Type == constant.Stream || !filepath.IsLocal(site.Alias) || filepath.Base(site.Alias) != site.Alias || site.Alias == "." {
			return result, errors.New("WAF requires an HTTP website")
		}
		name = filepath.Join("sites", site.Alias, "config.json")
	}
	base, err := filepath.EvalSymlinks(filepath.Join(install.GetPath(), "1pwaf", "data"))
	if err != nil {
		return result, err
	}
	filename := filepath.Join(base, name)
	resolved, err := filepath.EvalSymlinks(filename)
	if err != nil || resolved != filename {
		return result, fmt.Errorf("unexpected OpenResty WAF file: %s", name)
	}
	info, err := os.Stat(filename)
	if err != nil {
		return result, err
	}
	if !info.Mode().IsRegular() || info.Size() > 1024*1024 {
		return result, errors.New("invalid OpenResty WAF config file")
	}
	original, err := os.ReadFile(filename)
	if err != nil {
		return result, err
	}
	var data map[string]json.RawMessage
	if err := json.Unmarshal(original, &data); err != nil || data == nil {
		return result, errors.New("invalid OpenResty WAF config JSON")
	}
	if list != "" {
		result.Rules = data["rules"]
		if update != nil {
			var entries []json.RawMessage
			if len(update.Rules) > 512*1024 || json.Unmarshal(update.Rules, &entries) != nil || entries == nil {
				return result, errors.New("WAF rules must be a JSON array")
			}
			data["rules"] = update.Rules
		}
	} else {
		result.Switches = make(map[string]bool)
		for _, key := range basicWAFSwitches {
			var setting struct{ State string }
			if json.Unmarshal(data[key], &setting) == nil && (setting.State == "on" || setting.State == "off") {
				result.Switches[key] = setting.State == "on"
			}
		}
		if update != nil {
			for key, enabled := range update.Switches {
				if _, present := result.Switches[key]; !present {
					return result, fmt.Errorf("unsupported WAF switch: %s", key)
				}
				var setting map[string]json.RawMessage
				if err := json.Unmarshal(data[key], &setting); err != nil {
					return result, err
				}
				setting["state"] = json.RawMessage(`"off"`)
				if enabled {
					setting["state"] = json.RawMessage(`"on"`)
				}
				data[key], err = json.Marshal(setting)
				if err != nil {
					return result, err
				}
			}
		}
	}
	if update == nil {
		return result, nil
	}
	content, err := json.MarshalIndent(data, "", "  ")
	if err != nil {
		return result, err
	}
	if err = writeNginxFileAtomic(filename, append(content, '\n')); err != nil {
		return result, err
	}
	if err = opNginx(install.ContainerName, constant.NginxCheck); err == nil {
		err = opNginx(install.ContainerName, constant.NginxReload)
	}
	if err != nil {
		return result, errors.Join(err, writeNginxFileAtomic(filename, original))
	}
	return result, nil
}
