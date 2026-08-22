using System;
using Comfort.Common;
using EFT;
using EFT.Trading;
using SwiftXP.SPT.Common.Sessions;
using SwiftXP.SPT.ShowMeTheMoney.Client.Contexts.Holders;

namespace SwiftXP.SPT.ShowMeTheMoney.Client.Extensions;

public static class TraderClassExtensions
{
    public static SupplyData? GetSupplyData(this Trader trader) =>
        trader._supplyData;

    public static async void UpdateSupplyData(this Trader trader)
    {
        try
        {
            if (trader._supplyData is null)
            {
                Result<SupplyData> result = await SptSession.Session.GetSupplyData(trader.Id);
                if (result.Failed)
                {
                    PluginContextHolder.Current.SptLogger?
                        .LogError("Unable to update supply data for trader(s)! Plug-in will not work properly without that data");

                    return;
                }

                trader._supplyData = result.Value;
            }
        }
        catch (Exception exception)
        {
            PluginContextHolder.Current.SptLogger?
                .LogException(exception);
        }
    }
}