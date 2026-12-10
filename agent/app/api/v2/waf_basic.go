package v2

import (
	"strconv"

	"github.com/1Panel-dev/1Panel/agent/app/api/v2/helper"
	"github.com/1Panel-dev/1Panel/agent/app/service"
	"github.com/gin-gonic/gin"
)

func (b *BaseApi) GetBasicWAF(c *gin.Context) {
	websiteID, err := strconv.ParseUint(c.DefaultQuery("websiteID", "0"), 10, 32)
	if err != nil {
		helper.InternalServer(c, err)
		return
	}
	config, err := service.BasicWAF(uint(websiteID), c.Query("list"), nil)
	if err != nil {
		helper.InternalServer(c, err)
		return
	}
	helper.SuccessWithData(c, config)
}

func (b *BaseApi) SaveBasicWAF(c *gin.Context) {
	var req struct {
		WebsiteID uint   `json:"websiteID"`
		List      string `json:"list"`
		service.BasicWAFConfig
	}
	if err := helper.CheckBindAndValidate(&req, c); err != nil {
		return
	}
	if _, err := service.BasicWAF(req.WebsiteID, req.List, &req.BasicWAFConfig); err != nil {
		helper.InternalServer(c, err)
		return
	}
	helper.SuccessWithData(c, nil)
}
