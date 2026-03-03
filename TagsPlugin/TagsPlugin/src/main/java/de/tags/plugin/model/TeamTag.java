package de.tags.plugin.model;
import java.util.UUID;
public class TeamTag {
    private final UUID ownerUUID;
    private String name, colorCode;
    public TeamTag(UUID ownerUUID, String name, String colorCode) {
        this.ownerUUID = ownerUUID; this.name = name; this.colorCode = colorCode;
    }
    public UUID getOwnerUUID()          { return ownerUUID; }
    public String getName()             { return name; }
    public String getColorCode()        { return colorCode; }
    public void setName(String name)    { this.name = name; }
    public void setColorCode(String c)  { this.colorCode = c; }
    public String getFormatted()        { return colorCode.replace("&", "\u00a7") + "[" + name + "]"; }
}
